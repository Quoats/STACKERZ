extends Node3D

## The 2.5D world map (Super Mario 3D World style). Everyone walks a little
## diorama together; use the player's bound enter key to activate a location.
## Online it's a lockstep round like a stage: every machine walks the same map
## from the same inputs, and the host moves everyone on when a level or pipe is
## picked. The World Editor's "Play this map" shows its unsaved map here
## (Session.map_test).

const MAP_SCENE := "res://scenes/map.tscn"
const Pickups := preload("res://scripts/entities/pickups.gd")
const HURT_INVULN := 2.0
const GOAL_COINS := 50
const MAP_SPRING_BOUNCE := MapPlayer.JUMP * 1.45  # (a level spring: -1300 vs a -900 jump)
const MAP_BUMPER_BOUNCE := MapPlayer.JUMP * 0.78
const MAP_BUMPER_LAUNCH := 8.0
const MAP_INTERACTIVE_COOLDOWN := 0.65
const MAP_FAN_ACCEL := 13.0
const MAP_GEYSER_ACCEL := 20.0
const MAP_GEYSER_ACTIVE_TIME := 0.65
const PITCH := deg_to_rad(58.0)
const PITCH_MIN := deg_to_rad(6.0)  # (low enough to look out at the sky)
const PITCH_MAX := deg_to_rad(80.0)
## Tilted on past PITCH_MIN the camera looks up instead, to the sky and the stars (down to this: nearly straight
## up), and as it does it draws in to their head, as Odyssey's and Breath of the Wild's do: the arm shortens to
## SKY_DIST and its pivot rises SKY_HEAD, all the way in by SKY_IN of looking up - so it never swings down into
## the ground behind them. Up close the figures it's in amongst hide (MapPlayer.cam_hide), the sky clear.
const LOOK_UP_MIN := deg_to_rad(-80.0)
const SKY_IN := deg_to_rad(45.0)
const SKY_DIST := 1.4
const SKY_HEAD := 0.55
const SKY_HIDE := 2.4   # (a figure this near the camera, drawn in: hidden)
const MOUSE_TURN := 0.003      # radians per pixel of mouse
## The course camera (a 3D level's, MapData.camera_mode): low behind the group, facing the way on.
const COURSE_PITCH := deg_to_rad(36.0)
const COURSE_PITCH_MIN := deg_to_rad(5.0)   # (low enough to look along the ground: it rides up over hills)
const COURSE_PITCH_MAX := deg_to_rad(62.0)
const POP_POWER_SIZE := 0.7              # a power-up out of a ? box: this tall (map units)
const COURSE_AHEAD := 2.2               # it looks this far ahead of the group (the way the camera faces)
const COURSE_AHEAD_SOLO := 0.6          # ...not so far with one player: they stay in the middle of the screen
const CAM_CLEAR := 1.1                  # the camera keeps this far above the ground, and its view over hills
const STICK_TURN := 2.4        # radians a second at full right stick
const STICK_DEADZONE := 0.2
const NODE_RADIUS := 1.0
const POWER_CYCLE: Array[String] = ["speed", "jump", "triple_jump", "speed", "jump", "triple_jump"]
const OPENING_TIME := 5.5      # a fresh save's first look at World 1: the camera swoops down...
const OPENING_SKIP := 0.8      # ...and Jump skips it after this long
const BEAM_UP_TIME := 0.2
## Fast travel: P1 holds LB / RB (Q / R) this long - a ring fills on the HUD - and everyone beams to the
## previous / next world. (A tap is nothing: RB is a pad's Grab / throw too.)
const TRAVEL_HOLD := 1.0
const TRAVEL_SHOW := 0.12  # (the ring shows once it's plainly a hold, not a tap)
const BEAM_FLY_TIME := 0.55
const BEAM_DOWN_TIME := 0.35

enum Beam { NONE, UP, FLY, DOWN }

## Optional input source (tests): func(slot, tick) -> Vector3(move_x, move_y, held).
var input_provider := Callable()
var tick := 0
var _provided_prev: Dictionary = {}
var _idle_pads: Dictionary = {}  # controllers not playing yet (drop in), primed once seen
var _wire: Dictionary = {}       # online: slot -> its slot in the lockstep (World._wire)
var _joining: Dictionary = {}    # online: device -> true, asked the host to drop in
var _net_bots: NetBots           # online: this machine's own Bots page
## The online round driving this map (scripts/net/lockstep.gd), null in local play.
var lockstep: Lockstep = null
var _waiting := 0

var map: MapData
var players: Array[MapPlayer] = []
var followers: MapFollowers
var throw_hints: MapThrowHints
var camera: Camera3D
## Where the island's sounds are heard from: on the camera's line toward who it follows, never further out than
## EARS_NEAR through the usual zoom (the zoom setting and the normal framing, so zooming out doesn't muffle them);
## only a shot pulled out past that (a wide group, the openings) takes them further off, by as much more.
var ears: AudioListener3D
const EARS_NEAR := 10.5   # (world units: the camera's distance at full zoom in, alone)
const EARS_USUAL := 21.0  # (the camera's usual distance at no extra zoom, alone: _update_camera's dist)
var cam_yaw := 0.0             # which way round this machine's camera is (online, each machine has its own)
var cam_pitch := PITCH
var hud: Hud
var _hub := InputHub.new()  # up_jumps is switched off in _ready: W / Up walk forward here
var _devices: Dictionary = {}
var _cam_target := Vector3.ZERO
var course_yaw := NAN          # the course camera's way on (NAN: the free, island camera)
var _look_t := 0.0             # since the camera was last turned by hand
var _cam_dist := 14.0
var _blocks: Array[Dictionary] = []   # {node, key, used, base_y, bump}
var _chests: Array[Dictionary] = []   # MapBuilder.chest's
const CHEST_GRAB_BUFFER := 8           # ticks a GRAB press keeps opening a chest you then reach
var _grab_buf: Dictionary = {}         # slot -> ticks left
var sanctuary: PetSanctuary = null  # everyone's pets at home (the Pet Sanctuary only)
var digs: PetDigs = null   # the island's buried treasure (a pet with a good nose finds it)
var _perks_due := true  # the buddies' perks to be given out again (PetGrowth.give_perk)
var _coins: Array[Dictionary] = []    # {node, key, kind, power}
var grounds: MapGrounds  # the course grounds: crumble slabs, bounce pads, conveyors, molten lava
var _crowns: Array[Dictionary] = []  # the island crowns' sprites (MapBuilder.crown_look: 3D or the picture, live)
var _travel_plate: Control       # the bottom-right fast-travel hold (level with the hints)
var _hint_plate: Control         # the bottom-left button hints (hidden on a phone held upright: they'd run under the P1 card)
var _hint_row: HBoxContainer
var _travel_row: HBoxContainer
var _portals: Array[Node3D] = []  # a 3D section's ring portals (MapBuilder.portal): out to the level, and the way in
var _portal_pull := Vector3.INF   # leaving through one: everyone's drawn into its middle (presentation)
var _portal_arrive := -1.0        # ...and spun out of the way-in one on arriving (presentation, seconds)
const PORTAL_ARRIVE := 0.7
var _interactives: Array[Dictionary] = []  # map interactions with deterministic cooldowns and timers
var enemies: MapEnemies
var weapons: MapWeapons    # the spin-button power-ups' shots
var carry: MapCarry        # the loose props you can pick up and throw
var _mini: MiniPause          # the small pause and inventory pop-ups (local play)
var _wheels := {}             # slot -> PowerWheel: this machine's players' power-up wheels, open
var things: MapThings
var visitors: MapVisitors   # today's golden runaway or travelling shopkeeper
var cave: MapCave = null  # the island's hidden flooded cave, or none (MapCave)
var props: MapProps  # the guides, the helper, caged sprouts, signs and mounts as 3D models
var arenas: MapArenas  # boss arenas: walls up round a boss fight, with its intro
var mounts: MapMounts  # the mounts, ridden as in the levels
var faith: MapFaith      # light against darkness: chapels, shadows, scrolls, fruit, armor, the Deceiver (islands only)
var bubbles: MapBubbles  # NSMBW bubbles: knocked out, a friend pops you back in
var game: MapGame = null  # a party game's 3D version (Battle, a minigame): its rules (World.minigame keeps the scores)
var _game_results_t := -1.0  # ...over: the results showing this much longer (simulation)
var _sea_y := -0.35    # the sea's surface (MapData.sea_y: under the lowest land)
## An open island's sea is water you swim in (not a fall): a floor SEA_DEPTH under it, and a soft edge SEA_MARGIN
## cells out from the island's ground that turns you back.
var open_sea := false
const SEA_DEPTH := 7.0
const SEA_MARGIN := 3.0
var _seed_label: Label  # the HUD's count of the seeds found out here, of how many
var _shake := 0.0      # presentation: the camera's jolt (shake())
var _shake_rng := RandomNumberGenerator.new()
var checkpoints: Array[Vector3] = []  # reached this visit: where a hurt player can land
var _node_vis: Dictionary = {}        # node id -> {medals: [Sprite3D], ...}
var _paused := false
var _pause_by := -1
var _pause_sel := 0
var _menu: MapMenu = null
var _own: OwnMenus = null    # online: each player's own full inventory and shop, nobody else stopping (OwnMenus)
var _menu_view: Control = null  # the open menu's own screen (MapMenu.make_view), else the HUD panel
var _menu_from_pause := false
var _beam := Beam.NONE
var _pop := {}   # out of a stump on arrival: {t, centre, land: {slot: spot}, at: {slot: launch time}, end} (_tick_pop)
var _pop_pending := {}  # the stump they came out of, till the island starts (_start_opening)
var _dive := {}  # into a stump: {p, t, from, centre, r, dir, land_from} (_tick_dive), else empty
var _door := {}  # into a level through its door: {p, t, from, front, inside, mouth, ent, path, id} (_tick_door)
var _beam_t := 0.0
var _beam_target: Dictionary = {}
var _beam_world := ""      # fast travel to another world: its map (the beam takes everyone there)
var _travel_t := 0.0       # how long P1's held LB / RB
var _travel_dir := 0
var _travel_spent := false # it went off (or the press grabbed someone): nothing more till it's let go
var _travel_ring: MiniMenu.Ring
var _settings_open := false
var _settings_sel := 0
var _controls_open := false
var _rebind: RebindPage = null
var _menu_axis: Dictionary = {}
var _menu_side: Dictionary = {}
var _leaving := false
var _card: PanelContainer
var _card_label: Label       # a notice's words...
var _card_level: LevelCard   # ...or the place you're on
var _card_action: HBoxContainer
var _card_base_action := ""   # what the sign's button does (Open, Play...)
var _card_shows_action := ""  # ...and what it says now (Buy, with the shop open)
var _card_medals: Array[TextureRect] = []
var _card_for := ""
var _card_slot := -1  # whose the level card is: the first to step on, until they step off
var _bank_label: Label
var _sprout_label: Label     # an island's sprouts freed, of its cages (the top bar)
var _island_cages: Array = []  # their keys in Session.map_taken
var _seed_icon: TextureRect   # the top bar's seed: its sprite till its 3D model's picture is ready (IconStudio)
var _level_tally := Callable()  # a level's 3D part: refreshes the HUD's count of its crowns, seeds, sprouts
var _fade: ColorRect
var _t := 0.0
var _zoom_k := 1.0  # the camera zoom setting as used right now (_update_camera)
var _opening_t := 0.0  # a fresh save's opening cinematic: time left (simulation, so it's the same online)


func _ready() -> void:
	Net.mark("scene read")
	HitchLog.mark("island: ready starts")
	InputHub.in_map = true  # (E spins on a keyboard; Q / R fast travel)
	_hub.up_jumps = false
	RigModel.watch_start()
	Vfx.layer_3d = self
	if in_section():
		tick = int(section.get("tick", 0))  # (more of the level's own round: its ticks carry on)
		Net.set_up_jumps(false)
	else:
		get_viewport().world_2d = World2D.new()
		Session.hubs.clear()  # (out on an island: any 2D hub's doors are behind us)
		Session.hub_arrive = ""
	lockstep = Net.lockstep
	if lockstep != null:
		# A fresh physics space, so collision query order never depends on what this
		# machine ran before. (Godot 4.3 logs a harmless "scenario is null" error
		# whenever a viewport's World3D is replaced.)
		get_viewport().world_3d = World3D.new()
		for e in Session.roster:
			_wire[int(e.slot)] = int(e.slot)
		if in_section():
			_wire = (section.get("wire", {}) as Dictionary).duplicate()
		input_provider = func(slot: int, t: int) -> Vector3: return lockstep.input_for(int(_wire.get(slot, slot)), t)
		lockstep.read_yaw = func(device: int) -> float: return yaw_of(_slot_of_device(device))  # (this machine's camera: theirs in splitscreen)
		Net.bot_reader = _think_for  # (the host's bots think here, and their presses go out like anyone's)
		Net.desync_detected.connect(_on_desync)
	if Session.roster.is_empty():
		if not (Session.phone_web() and not InputHub.pads().is_empty()):  # (a phone with a pad: the pads alone)
			Session.roster.append({slot = 0, device = InputHub.KB_A, color = 0})
		for d in InputHub.pads():
			if Session.roster.size() < Session.MAX_PLAYERS:
				Session.roster.append({slot = Session.roster.size(), device = d, color = Session.roster.size()})
	if in_section():
		if section.has("dict"):  # (the level's own section, from inside its file)
			map = MapData.from_dict(section.dict, str(section.get("path", "")))
		else:
			map = MapData.load_file(str(section.get("path", "")))
	elif Session.map_test and Session.world_edit.has("map") and Session.map_path == str(Session.world_edit.get("path", "")):
		map = MapData.from_dict(Session.world_edit.map, Session.map_path)
	else:
		map = MapData.load_file(Session.map_path)
	if map == null:
		map = MapData.load_file("res://maps/world_1.json")
	map.ensure_ground()
	map.open_all = in_section()
	map.arrive_portal = in_section() and str(section.get("from", "")) != ""
	_sea_y = map.sea_y()
	MapPlayer.sea_y = _sea_y
	open_sea = map.has_relief() and not in_section()
	_build_environment()
	HitchLog.mark("island: _build_environment done")
	_build_world()
	HitchLog.mark("island: _build_world done")
	_build_horizon()
	HitchLog.mark("island: _build_horizon done")
	_spawn_players()
	HitchLog.mark("island: _spawn_players done")
	_start_game()
	throw_hints = MapThrowHints.new(self)
	add_child(throw_hints)
	add_child(MapCrosshair.new(self))
	add_child(MapTags.new(self))  # (every name tag: one draw)
	add_child(SyncSound.new(self))
	followers = MapFollowers.new()
	add_child(followers)
	followers.map = map  # (their spots go on the ground: MapFollowers.on_ground)
	followers.setup(players)
	camera = Camera3D.new()
	camera.fov = 34.0
	camera.far = 400.0 if not map.has_relief() else 1100.0  # (an open island: its neighbours on the horizon)
	add_child(camera)
	camera.make_current()
	ears = AudioListener3D.new()  # (where the sounds are heard from: _place_ears)
	add_child(ears)
	ears.make_current()
	split = MapSplit.new(self, camera)
	add_child(split)
	var soul_light := SoulLight.new(func() -> Array:  # (each player's circle of Light or Dark, in their own view: not in a party game)
		var out: Array = []
		if game != null:
			return out
		for p in players:
			if p.out or BotBrain.is_bot(int(_devices.get(p.slot, 0))):
				continue
			var at := p.global_position + Vector3.UP * 0.8
			if not p.bubble:
				var c: Vector2i = map.cell_of(p.global_position)
				SoulLight.explore(p.slot, Vector2i(c.x / 3, c.y / 3))  # (somewhere new: brighter)
			out.append([p.slot, split.on_screen(at) if split != null else (Vector2.INF if camera.is_position_behind(at) else camera.unproject_position(at))])
		return out)
	if in_section():  # (a level's 3D part: its version all round, as its 2D level)
		soul_light.realm = {"dark": -1.0, "light": 1.0}.get(Lighting.realm(), 0.0)
		soul_light.theme_dark = float(Lighting.spec(map.theme).players) > 0.0
	if Session.experimental():
		add_child(soul_light)
	else:
		soul_light.free()
	course_yaw = _course_yaw()  # (a level's 3D part: the course camera)
	if not is_nan(course_yaw):
		for pt in _portals:  # (its portals turned to the camera's way on: seen face on, swirl and all)
			pt.rotation.y = course_yaw
	_update_camera(0.0, true)
	_build_hud()
	HitchLog.mark("island: _build_hud done")
	bubbles.place_dark()  # (back with no lives left: in a dark bubble at the chapel)
	Music.ambience("map" if map.theme in ["meadow", "snow"] else map.theme)
	_fade_in()
	if game != null:
		if _hint_plate != null:
			_hint_plate.visible = false
		hud.set_title("Minigame  " + game.mg.title())
		hud.flash(game.rules(), 3.0)
		_game_hud()
		return
	if in_section():
		if str(section.get("from", "")) != "":  # (a level that starts in 3D has no 2D to go back to)
			hud.flash("3D section: the exit portal takes you back", 2.4, null, Color.GOLD)
		return  # (the level's music plays on: it's still the level)
	if lockstep == null and Loading.busy():
		_opening_wait = true  # (offline the island ticks behind the loading screen: the opening waits until it lifts)
	else:
		_start_opening()  # (online nothing ticks until every machine has loaded: at once, the same tick everywhere)
	Music.play(Music.island_track(map.theme), 1.0)
	if collide == null:  # (still behind the loading screen, before anyone's round starts: not in its first tick)
		collide = MapCollide.new(self, null, true)
	Net.mark("map built")
	var read := Preload.world(Session.map_path)  # (every stage it leads to, read ahead: still behind the loading screen)
	Net.mark("%d stages read ahead" % read)


## A party game in 3D (World.minigame3d: the lobby's 2D / 3D switch): its rules over this section, everyone
## spread round the arena, and its name and rules up as in the 2D one.
func _start_game() -> void:
	if not in_section():
		return
	var lw: Variant = section.get("world")
	if not is_instance_valid(lw) or not bool(lw.get("minigame3d")) or lw.get("minigame") == null:
		return
	game = MapGame.new(self, lw.get("minigame"), map.extra.get("game", {}) if map.extra.get("game") is Dictionary else {})
	game.place_players()


## A coin that wasn't in the map's file (Coin Rush: back where one was taken, a burst, knocked loose).
func spawn_coin(at: Vector3, came_back := false) -> void:
	var sp := Sprite3D.new()
	var c := map.cell_of(at) if map != null else Vector2i.ZERO
	var look := CoinKinds.ordinary(c.x, c.y, false)  # (gold, silver or bronze; never red: worth one)
	sp.texture = Art.icon(look)
	sp.set_meta(&"icon", look)
	sp.pixel_size = 0.03
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.position = at
	add_child(sp)
	MapBuilder.coin_model(sp, Styles.models("items"))
	_coins.append({"node": sp, "key": "", "kind": "coin", "look": look})
	if came_back:
		Vfx.spawn("sparkle", at)


## An enemy beaten: coins pop out of it, up and over in a ring round where it fell, to go and grab (not in a
## party game: they keep their own coins). In the sim, like every coin: the same ones on every machine.
func pop_coins(at: Vector3, n: int) -> void:
	if game != null or map == null:
		return
	var turn := fposmod(at.x * 1.7 + at.z * 2.3, TAU)
	for i in n:
		var out := DetMath.yaw(Vector3(0.9 + 0.25 * float(i % 2), 0, 0), turn + TAU * float(i) / float(n))
		var land := map.safe_spot(at + out, i, 0.6)
		spawn_coin(land)
		var top := at + Vector3(out.x * 0.3, 1.5, out.z * 0.3)
		_coins[_coins.size() - 1].pop = {"t": -0.04 * float(i), "from": at + Vector3(0, 0.5, 0), "top": top, "land": land}
	Sfx.play(&"coin", at, 1.2)


## The game's over: its results, as the 2D one shows them, and on after a few seconds (Jump skips).
func _game_over() -> void:
	_game_results_t = Tuning.RESULTS_TIME + 2.0
	_game_results_skip = _game_results_t - 3.0
	var lw: Node = section.get("world")
	Music.stop(0.3)
	Sfx.play(&"clear")
	hud.show_clear(lw.call(&"minigame_results"))
	hud.doves()


## The level's over, in here: its goal flag's been touched (by `goal_slot`), or nobody has a life left (-1). Its results
## come up over this, at the end of the tick, and everyone stays where they are till they're read.
func level_over(goal_slot: int) -> void:
	if _level_end == NOT_OVER and _game_results_t < 0.0 and _section_exit.is_empty():
		_level_end = goal_slot


func _end_level() -> void:
	var lw: World = section.get("world")
	_menu = null
	_close_menu_view()
	_mini.close_all()
	if _own != null:
		_own.close_all()
	lw.end_in_section(_level_end)
	_game_results_t = lw._results_t
	_game_results_skip = lw._results_skip
	_level_end = NOT_OVER
	_cheering = not lw._game_over


const NOT_OVER := -2
var _level_end := NOT_OVER
var _cheering := false
var _game_results_skip := 0.0


## The results are up: read, and on after a few seconds (Jump goes on sooner). true: nothing else goes on.
func _tick_results(dt: float) -> bool:
	if _game_results_t < 0.0:
		return false
	_game_results_t -= dt
	var skip := _game_results_t < _game_results_skip and players.any(func(p: MapPlayer) -> bool:
		return p.input.just(InputFrame.JUMP) and not BotBrain.is_bot(int(_devices.get(p.slot, 0))))
	for p in players:
		p.input = InputFrame.empty()
	if _game_results_t <= 0.0 or skip:
		var lw: Node = section.get("world")
		if bool(lw.call(&"open_podium", hud)):
			_game_results_t = NightPodium.TIME
			_game_results_skip = Tuning.RESULTS_TIME - 1.0
			return true
		_game_results_t = 0.0
		_leaving = true
		lw.call(&"_leave_results")
		return true
	if _cheering:  # (a level cleared: everyone lands, and cheers)
		for p in players:
			if p.bubble or p.out:
				continue
			if p.cheer_t <= dt * 1.5:
				p.cheer_t = MapPlayer.CHEER_TIME
			p.step(dt, Vector3.ZERO)
		MapStacking.sync(players, dt)
	return true


func _game_hud() -> void:
	hud.set_time(game.mg.clock())
	for p in players:
		hud.set_card_score(p.slot, game.mg.score_text(p.slot), p.out)


## A level's 3D section (World.enter_section) rather than a world map: it starts at its Start, its pipes
## lead back into the level, its goal flag clears the level, and the level's own round carries on.
var section: Dictionary = {}
var collide: MapCollide = null  # the players move by plain sums (no physics contacts): the same on every machine
var _section_exit := ""  # leaving by this portal, once the fade's done (" ": the one they came in by)
var _section_t := 0.0
var _section_fade := 0.4
const SECTION_FADE := 0.4
const RACE_SPAN := 30.0      # a 3D race's camera: this much of the course across, plus the runners' spread
const PORTAL_FADE := 1.0     # (through a portal: time to be drawn in first)


## The portals' pull on everyone's picture (MapPlayer.portal_k): drawn in when leaving through one, spun
## out of the way in on arriving.
func _portal_present(delta: float) -> void:
	if _portal_arrive < 0.0 and map != null and map.arrive_portal and not _portals.is_empty() and is_instance_valid(_portals[0]):
		_portal_arrive = 0.0
	var k := 0.0
	var at := Vector3.ZERO
	if _portal_pull != Vector3.INF and _leaving:
		k = clampf(1.0 - _section_t / maxf(_section_fade - SECTION_FADE * 0.5, 0.01), 0.0, 1.0)
		at = _portal_pull
	elif _portal_arrive >= 0.0 and _portal_arrive < PORTAL_ARRIVE:
		_portal_arrive += delta
		k = clampf(1.0 - _portal_arrive / PORTAL_ARRIVE, 0.0, 1.0)
		var way_in: Node3D = _portals[0]
		for pt in _portals:  # (the Start's: the one nearest the start of the course)
			if is_instance_valid(pt) and pt.get_meta("start", false):
				way_in = pt
		at = way_in.get_meta("middle")
	else:
		return
	for p in players:
		p.portal_k = 0.0 if p.out else k
		p.portal_at = at


func in_section() -> bool:
	return not section.is_empty()


## This section's level has a side-on part to go back to (a 3D-only level - the 3D party games - has none).
func _has_side_on() -> bool:
	var lw: Node = section.get("world")
	if lw == null or not ("level" in lw):
		return true
	var lv: Level = lw.get("level")
	return lv == null or not lv.three_only()


## Back to the level (simulation: every machine on the same tick), after a short fade.
func leave_section(portal: String, fade := SECTION_FADE) -> void:
	if not _section_exit.is_empty():
		return
	_section_exit = portal if portal != "" else " "
	_section_fade = fade
	_section_t = fade
	_leaving = true
	hud.hide_panel()
	var tw := create_tween()
	if fade > SECTION_FADE:
		tw.tween_interval(fade - SECTION_FADE)  # (watch them go in first)
	tw.tween_property(_fade, "color:a", 1.0, SECTION_FADE * 0.9)


## Out through the ring portal at node `n` (a section's way back to its 2D level): everyone's drawn into
## its middle, as the level's portals do, then the fade.
func leave_by_portal(n: Dictionary) -> void:
	if not _section_exit.is_empty():
		return
	var top := map.cell_top(map.node_cell(n))
	_portal_pull = top + Vector3(0, MapBuilder.PORTAL_H * 0.5 + 0.05, 0)
	for pt in _portals:
		if is_instance_valid(pt) and (pt.get_meta("middle", Vector3.INF) as Vector3).distance_to(_portal_pull) < 0.5:
			_portal_pull = pt.get_meta("middle")
	Sfx.play(&"tp_join")
	Vfx.spawn("sparkle", _portal_pull)
	leave_section(str(n.get("portal", "")), PORTAL_FADE)


# ============================================================================
# Building
# ============================================================================

func _build_environment() -> void:
	for n in MapBuilder.environment(map.theme, map.skybox()):
		add_child(n)
		if map.extra.has("game") and n is WorldEnvironment and (n as WorldEnvironment).environment != null:
			var env := (n as WorldEnvironment).environment  # (a party arena: lit to be read, as its 2D level is)
			env.ambient_light_energy = maxf(env.ambient_light_energy, 1.0) * 1.6
	var realm := Lighting.realm() if in_section() else ""
	if realm != "":
		_realm_look(realm)
	elif not in_section() and not map.extra.has("game") and Session.experimental():  # (an island: its sky through the day and night)
		var env: Environment = null
		var sun: DirectionalLight3D = null
		for n in get_children():
			if n is WorldEnvironment:
				env = (n as WorldEnvironment).environment
			elif n is DirectionalLight3D:
				sun = n
		add_child(DayNight.new(env, sun, func(text: String) -> void: _show_card_text(text)))
	if Session.settings.get("lighting", true):  # the levels' vignette, under the HUD
		var vig := float(Lighting.THEMES.get(map.theme, Lighting.THEMES.meadow).vignette) * 0.8
		add_child(Lighting.vignette_layer(0.6 if realm == "dark" else (vig * 0.5 if realm == "light" else vig)))


## A level's 3D part in its Dark version (dim, cold, colour drained, thick violet haze) or its Light one (warm,
## bright, golden): as the party came into the level (Session.level_realm). Presentation only.
func _realm_look(realm: String) -> void:
	var dark := realm == "dark"
	for n in get_children():
		if n is WorldEnvironment and (n as WorldEnvironment).environment != null:
			var env := (n as WorldEnvironment).environment
			env.adjustment_enabled = true
			env.ambient_light_energy *= 0.75 if dark else 1.1  # (the rest of the look: SoulLight's grade)
			env.ambient_light_color = env.ambient_light_color.lerp(Color(0.45, 0.35, 0.7) if dark else Color(1.0, 0.92, 0.7), 0.5)
			env.adjustment_saturation *= 0.85 if dark else 1.05
			env.adjustment_brightness = 0.92 if dark else 1.03
			if dark:
				env.fog_enabled = true
				env.fog_light_color = Color(0.16, 0.1, 0.24)
				env.fog_density = maxf(env.fog_density, 0.0024) * 6.0
			else:
				env.glow_enabled = true
				env.glow_intensity += 0.15
		elif n is DirectionalLight3D:
			var sun := n as DirectionalLight3D
			sun.light_energy *= 0.6 if dark else 1.1
			sun.light_color = sun.light_color.lerp(Color(0.55, 0.5, 0.95) if dark else Color(1.0, 0.88, 0.6), 0.5)


func _build_world() -> void:
	_find_fresh()
	var made := MapBuilder.build(self, map, {
		"fresh": _fresh,
		"unlocked": map.is_unlocked,
		"cleared": map.is_cleared,
		"medal": Session.has_medal,
		"taken": func(key: String) -> bool: return Session.map_taken.has(key) or Session.has_island_crown(key),
		"seed": has_seed,
		"verses": str(_level_world().get(&"level_key")) if _level_world() != null else map.path,
		"seed_base": int(_level_world().call(&"seed_base", str(section.get("path", "")))) if _level_world() != null else 0,
	})
	_seeds_total = int(made.get("seeds", 0))
	HitchLog.mark("  world: MapBuilder.build done")
	_trails = made.get("trails")
	_places = made.get("places", {})
	_blocks.assign(made.blocks)
	_coins.assign(made.coins)
	_chests.assign(made.chests)
	for c in _chests:
		MapBuilder.chest_model(c, Styles.models("items"))  # (3D chests with the Items style; sprites as the fallback)
	for c in _coins:
		if _coinish(c):
			MapBuilder.coin_model(c.node, Styles.models("items"))  # (shiny 3D coins likewise)
	HitchLog.mark("  world: chest and coin models")
	cave = MapCave.of(map)  # (an island's hidden flooded cave: its warps and its cage go in with the rest)
	MapCave.current = cave
	if cave != null:
		cave.build(self, made, func(key: String) -> bool: return Session.map_taken.has(key))
	_greens_setup()
	_interactives.assign(made.interactives)
	_portals.assign(made.portals)
	_crowns.assign(made.crowns)
	grounds = MapGrounds.new(self, made.crumbles)  # (crumble, bounce pads, conveyors, molten lava)
	MapEnemies.models_on = Styles.models("enemies")  # (enemies and bosses as 3D models: their style)
	Session.setting_changed.connect(_on_setting_changed)
	HitchLog.mark("  world: cave, greens, grounds")
	enemies = MapEnemies.new(map, self, self)
	weapons = MapWeapons.new(self, enemies, self)
	carry = MapCarry.new(self, made.get("loose", []))
	MapPlayer.carry = carry
	MapPlayer.weapon_hook = weapons.fire
	MapStacking.lock_hook = weapons.throw_target
	MapPlayer.water_hook = func(at: Vector3) -> float:
		if cave != null and cave.contains(at):
			return cave.water_y  # (down in the island's cave: its own water)
		var c := map.cell_of(at)
		if open_sea and not map.has_ground(c.x, c.y):
			return _sea_y  # (an open island's sea: swimmable all round)
		return map.pool_surface(c)
	MapPlayer.safe_hook = func(at: Vector3) -> bool:
		var c := map.cell_of(at)
		return map.has_land(c.x, c.y)  # (molten lava and crumble are never where you come back)
	MapPlayer.grip_hook = func(at: Vector3) -> float:
		var c := map.cell_of(at)
		return MapPlayer.ICE_GRIP if map.ground_at(c.x, c.y) == "i" or Session.twist == "icy" else 1.0
	enemies.add_from(made.enemies)
	HitchLog.mark("  world: enemies")
	things = MapThings.new(map, self, self)
	things.add_from(made.things)
	HitchLog.mark("  world: things")
	visitors = MapVisitors.new(self, map, Session.island_of_map(map.path, map.name) if game == null and not in_section() and not Session.map_test else -1)
	if PetSanctuary.is_sanctuary(str(map.path)) and not in_section() and not Session.map_test:
		sanctuary = PetSanctuary.new(self, map)
	if visitors.island >= 0:
		digs = PetDigs.on_island(self, visitors, str(map.path))
	arenas = MapArenas.new(self, map, made.get("arenas", []), enemies)
	props = MapProps.new(self)
	add_child(props)
	props.models_on = MapEnemies.models_on
	props.add_from(made.props, map.theme, things)
	HitchLog.mark("  world: props")
	mounts = MapMounts.new(self, map, props)
	bubbles = MapBubbles.new(self)
	twins = MapTwins.new(self)
	MapPlayer.faith_speed = 1.0
	MapFaith.shield_on = false
	if MapFaith.wanted(self, map):
		Session.level_realm = ""  # (back on an island: no level's version till the next one's chosen)
		faith = MapFaith.new(self, map)
		add_child(faith)
	for id: String in made.medals:
		_node_vis[id] = {"medals": made.medals[id], "door": made.get("doors", {}).get(id)}


func _pipe_label(n: Dictionary) -> String:
	return MapBuilder.pipe_label(n)


# ============================================================================
# Players
# ============================================================================

func _spawn_players() -> void:
	var at_id := "start"
	if in_section():
		pass  # (a section always starts at its Start)
	elif Session.map_return.get("map", "") == map.path:
		at_id = str(Session.map_return.get("node", "start"))
	elif Session.map_arrive != "":
		var from := Session.map_arrive.get_slice("#", 0)
		var by := Session.map_arrive.get_slice("#", 1) if Session.map_arrive.contains("#") else ""
		_cine_pending = by == "cine"  # (fast travel, the campaign's start: the island's cinematic)
		var any_way := ""
		for n in map.nodes:
			if n.get("type", "") == "pipe" and str(n.get("to", "")) == from:
				any_way = str(n.id)
				if str(n.get("kind", "")) == by:
					at_id = str(n.id)
		if at_id == "start" and any_way != "":
			at_id = any_way
	if not in_section():
		Session.map_arrive = ""
	var n := map.node(at_id)
	if not n.is_empty() and str(n.get("type", "")) == "pipe" and str(n.get("kind", "")) != "bridge" and not in_section() 			and not map.open_all:
		_pop_pending = n  # (came down another island's stump: shot out of this one, once the island starts)
	if n.is_empty():
		n = map.node("start")
	if n.is_empty() and not map.nodes.is_empty():
		n = map.nodes[0]
	var base := map.cell_top(map.node_cell(n)) + Vector3(0, 0, 1.6) if not n.is_empty() \
		else map.cell_top(Vector2i(map.width / 2, map.depth / 2))
	if str(n.get("type", "")) in ["house", "minigame"]:  # (back out at its door)
		base = MapBuilder.stand_spot(map, n)
	# (an open island's spawn platform: everyone in a block round its middle, clear of the posts on its rim)
	var on_dais: bool = not n.is_empty() and str(n.get("type", "")) == "start" and map.has_relief() \
		and not map.extra.has("game") and not (map.open_all and map.arrive_portal)
	if on_dais:
		base = map.cell_top(map.node_cell(n))
	if Session.map_spawn_cell.x >= 0 and not in_section():
		base = map.cell_top(Session.map_spawn_cell)
		Session.map_spawn_cell = Vector2i(-1, -1)
		on_dais = false
	var rows := ceili(Session.roster.size() / float(4 if Session.roster.size() <= 12 else 6))
	for entry in Session.roster:
		var p := MapPlayer.new()
		p.setup(entry.slot, entry.color)
		p.set_powers(Session.map_powers_for(entry.slot))
		add_child(p)
		var k := players.size()
		var across := 4 if Session.roster.size() <= 12 else 6  # (more of them: more to a row)
		var row := float(k / across) - ((rows - 1) * 0.5 if on_dais else 0.0)
		p.global_position = map.safe_spot(base + Vector3((k % across - (across - 1) * 0.5) * 0.7, 0.3 * (k / across), row * 0.7), k, 0.9)
		p.last_safe = p.global_position
		players.append(p)
		_devices[entry.slot] = entry.device
		p.bot_owners = int(entry.get("bot_owners", 0))
		p.bot_skill = int(entry.get("bot_skill", 5))
		p.bot_traits = int(entry.get("bot_traits", BotBrain.DEFAULT_TRAITS))
		p.bot_warp = int(entry.get("bot_warp", BotBrain.WARP_DEFAULT))
		p.bot_learn = str(entry.get("bot_learn", ""))
		_hub.prime(entry.device)
		if not _pop_pending.is_empty():  # (still inside the stump till they're shot out: not drawn by it meanwhile, nor their pets)
			p.pop_land = p.global_position
			p.dive_gone = true
			p.popping = true
			p.pop_pets_t = -1.0
			p.dive_centre = map.cell_top(map.node_cell(_pop_pending))
	# (who came down the stump, or into this 3D part, on whose head: still there)
	var stacks: Array = section.get("stacks", []) if in_section() else ([] if _pop_pending.is_empty() else Session.map_stacks)
	Session.map_stacks = []
	StackSync.relink(players, stacks, func(r: MapPlayer, base: MapPlayer) -> void: MapStacking.attach(r, base, 0.0))
	if Session.twist == "stack" and in_section() and stacks.is_empty():  # (Remix: they start as a stack)
		for i in range(1, players.size()):
			if i % Remix.TOWER != 0:
				MapStacking.attach(players[i], players[i - 1], 0.0)


## Couch play (offline): a controller that isn't playing joins by pressing A /
## Start (any button on an unrecognised pad), beaming down beside P1. The
## inventory's Power-ups tab shows a "Press A to join" card in the Friends row.
func _drop_ins() -> void:
	if not can_drop_in():
		return
	var playing := {}
	for e in Session.roster:
		if lockstep == null or int(e.get("peer", 1)) == Net.my_peer():
			playing[int(e.device)] = true
	for d in InputHub.all_devices():
		if playing.has(d) or _joining.has(d):
			continue
		if not _idle_pads.has(d):
			_idle_pads[d] = true
			_hub.prime(d)  # a button already held when it showed up doesn't count
			continue
		if _hub.idle_keyboard(d):
			continue  # (nobody's pressing anything: nothing to read)
		var f := _hub.poll(d)
		if f.just(InputFrame.JUMP) or f.just(InputFrame.PAUSE) or (d >= 0 and not Input.is_joy_known(d) and f.pressed != 0):
			if InputHub.is_echo(d):  # (a gaming keyboard's own "pad", pressed with a key)
				continue
			if lockstep != null:  # (online the host says when they land: on every machine on the same tick)
				_joining[d] = true
				Net.roster_event({op = "join", device = d, name = Session.saved_name(d)})
				return
			drop_in(d)
			return


func can_drop_in() -> bool:
	return game == null and not (input_provider.is_valid() and lockstep == null) and players.size() < Session.MAX_PLAYERS and not _leaving


## Online: what a bot of the host's does next (Net.bot_reader), from how things are now.
func _think_for(device: int) -> Vector3:
	for p in players:
		if int(_devices.get(p.slot, -1)) == device:
			return BotBrain.think_map(p, self)
	return Vector3.ZERO


## A new player for `device`: the first free colour, beamed down beside P1. Online: `peer` is the
## machine they play on and `wire` their slot in the lockstep (RosterEvents).
func drop_in(device: int, peer := -1, wire := -1) -> MapPlayer:
	var slot := Session.roster.size()
	var taken := {}
	for e in Session.roster:
		taken[int(e.color)] = true
	var color := 0
	while taken.has(color) and color < Session.COLORS.size() - 1:
		color += 1
	var entry := {slot = slot, device = device, color = color}
	if lockstep != null:
		entry.peer = peer if peer >= 0 else Net.my_peer()
		_wire[slot] = wire if wire >= 0 else slot
		if int(entry.peer) == Net.my_peer():
			_joining.erase(device)
	Session.roster.append(entry)
	var p := MapPlayer.new()
	p.setup(slot, color)
	p.set_powers(Session.map_powers_for(slot))
	add_child(p)
	var side := 1.0 if slot % 2 == 1 else -1.0
	var anchor: MapPlayer = players[0] if not players.is_empty() else null
	p.global_position = map.safe_spot((anchor.global_position if anchor != null else Vector3.ZERO) + Vector3(side * 0.9, 0.0, 0.5), slot, 0.4)
	p.last_safe = p.global_position
	players.append(p)
	_devices[slot] = device
	_idle_pads.erase(device)
	_hub.prime(device)
	_perks_due = true
	if followers != null:
		followers.rebuild(p)
	if in_section():
		section.world.section_op(["in", device, int(entry.get("peer", -1)), int(_wire.get(slot, slot))])
	_roster_changed()
	hud.flash("%s joined!" % Session.tag_of(slot), 2.0, Hud.portrait(color, slot), Session.look_color(color))
	Vfx.sound(&"tp_join", p.global_position, color)
	return p


## `slot` leaves (the Power-ups tab's Drop out): they beam up and away, and
## everyone after them moves up a slot, with their lives, sprouts and power-ups.
func drop_out(slot: int) -> void:
	if players.size() <= 1:
		return
	var gone: MapPlayer = null
	for p in players:
		if p.slot == slot:
			gone = p
	if gone == null:
		return
	MapStacking.leave(gone)
	if gone.mount != "" and mounts != null:
		mounts.dismount(gone, false)
	if carry != null:
		carry.drop_by(gone)
	if _menu != null and _menu.owner_slot() == slot:
		_menu = null
		_close_menu_view()
	if _own != null:
		_own.close_all()  # (slots are about to move)
	if lockstep != null:
		var e := BotsPage._entry_in(slot)
		Net.roster_left(int(e.get("peer", 1)), int(e.get("device", -1)))
	Vfx.sound(&"tp_leave", gone.global_position, gone.color)
	hud.flash("%s left - see you!" % Session.tag_of(slot), 2.0, Hud.portrait(gone.color, gone.slot), Session.look_color(gone.color))
	players.erase(gone)
	if followers != null:
		followers.remove(gone)  # (their line goes with them)
	gone.queue_free()
	var remap := Session.drop_from_roster(slot)
	for p in players:
		p.slot = remap[p.slot]
		p.bot_owners = Session.remap_owners(p.bot_owners, remap)
		p.bot_traits = BotBrain.moved_follow(p.bot_traits, remap)
		p.tag.text = Session.tag_of(p.slot)
	for d: Dictionary in [_devices, _provided_prev, _wire]:
		var moved := {}
		for k in d:
			if remap.has(int(k)):
				moved[remap[int(k)]] = d[k]
		d.clear()
		d.merge(moved)
	if in_section():
		section.world.section_op(["out", slot])  # (the level does the same when it takes back over)
	_roster_changed()


## Someone joined or left: the cards, and an open menu's screen, start over.
func _roster_changed() -> void:
	if _mini != null:
		_mini.close_all()  # (slots may have moved)
	_place_card.call_deferred()  # (once the cards have taken their new size)
	_fill_tips()
	hud.roster_cards(Session.roster)
	for p in players:
		hud.refresh_roster_card(p.slot, p.powers)
	if _menu != null and _menu_view != null:
		_close_menu_view()
		_menu_view = _menu.make_view()
		if _menu_view != null:
			hud.add_child(_menu_view)
		_draw_map_menu()


## A spin or a ground pound right next to a chest opens it (a step of the
## simulation: what's inside changes the session the same way everywhere).
## Chest's tiers, map style: wood coins, iron a power-up for the next level,
## gold coins and a power-up, crystal a hat to keep.
func _open_chests() -> void:
	for p in players:  # GRAB counts for a few ticks (pressed just before reaching the chest)
		var left := int(_grab_buf.get(p.slot, 0))
		_grab_buf[p.slot] = CHEST_GRAB_BUFFER if p.input.just(InputFrame.GRAB) else maxi(left - 1, 0)
	for c in _chests:
		if c.opened:
			continue
		for p in bodies():
			var d := Vector2(p.global_position.x - c.at.x, p.global_position.z - c.at.z).length()
			if d > 1.6 or absf(p.global_position.y - MapPlayer.FEET - c.at.y) > 1.3:
				continue
			if p.spin_t > 0.0 or p.pound_impact_t > 0.0 or int(_grab_buf.get(p.slot, 0)) > 0:
				_grab_buf[p.slot] = 0
				_open_chest(c, p.who())
				break


func _open_chest(c: Dictionary, p: MapPlayer) -> void:
	p = BotBrain.loot_for(p, self)  # (a bot's find goes to its human)
	c.opened = true
	c.lid_t = 0.0
	Session.map_taken[c.key] = true
	var roll := absi(hash([c.key, "loot"]))
	var at: Vector3 = c.at + Vector3(0, 0.8, 0)
	Sfx.play(&"secret", at)
	Vfx.event(&"chest", at)
	for n in (c.node as Node).get_children():
		if n is AnimatedSprite3D:
			n.queue_free()  # (its twinkle)
	var text := ""
	match str(c.tier):
		"wood":
			var n := 10 + roll % 11
			Session.add_coins(p.slot, n)
			text = "%s found %d coins in a chest!" % [Session.tag_of(p.slot), n]
		"iron", "gold":
			var kind: String = Chest.POWERS[roll % Chest.POWERS.size()]
			if not kind in Pickups.POWER_KINDS:
				kind = "speed"
			Session.queue_power(p.slot, kind)
			p.set_powers(Session.map_powers_for(p.slot))
			text = "%s found %s in a chest!" % [Session.tag_of(p.slot), World.POWER_NAMES.get(kind, kind)]
			if c.tier == "gold":
				Session.add_coins(p.slot, 40)
				text += " (and 40 coins)"
				Vfx.spawn("firework_b", at + Vector3(0, 1.0, 0))
		"crystal":
			Vfx.spawn("firework_a", at + Vector3(-0.6, 1.2, 0))
			Vfx.spawn("firework_b", at + Vector3(0.6, 1.5, 0))
			var got := Chest.give_wearable(p.slot, roll)
			if got.is_empty():
				Session.add_coins(p.slot, 100)
				text = "%s found 100 coins in a crystal chest!" % Session.tag_of(p.slot)
			else:
				text = "%s found the %s in a crystal chest!" % [Session.tag_of(p.slot), Chest.wearable_name(got)]
	var more := PetGrowth.chest_more(p)
	if more > 0:  # (a Treasure Hunter's nose for the last few)
		Session.add_coins(p.slot, more)
		text += " (+%d: Treasure Hunter)" % more
	Session.save_economy()
	hud.refresh_roster_card(p.slot, p.powers)
	_show_card_text(text)
	Achievements.add("chests")
	if BotBrain.is_bot(int(_devices.get(p.slot, 0))):
		Achievements.add("bot_chests")


## The 3D player models too slow here (RigModel.watch): back to the billboards.
var _tally_t := 0.0  # till the next count


## The top bar's counts of what's been found here.
func _tally_finds() -> void:
	if _seed_label != null:
		_seed_label.text = "%d/%d" % [seed_found(), _seeds_total]
	if _green_label != null:
		_green_label.text = "%d/%d" % [green_found(), greens_needed()]
	if _gift_label != null:
		_gift_label.text = Session.faith_gifts()
	if _scroll_label != null:
		var scrolls := scroll_count()
		_scroll_label.text = "%d/%d" % [scrolls.x, scrolls.y]
	if _sprout_label != null:
		_sprout_label.text = "%d/%d" % [island_sprouts_found(), _island_cages.size()]
	if _level_tally.is_valid():  # (a level's 3D part: what's been found in this level)
		_level_tally.call()


## Every wallet of the players on the map, added up (the top-right tally).
func team_coins() -> int:
	var n := 0
	for p in players:
		n += Session.coins_of(p.slot)
	return n


## Splitscreen: a small compass on top of each of this machine's players' cards, turned as that player's own view
## is (the big one along the top only follows the first view's camera). Below the card when it's in the top row.
func _card_compasses(on: bool, dt: float) -> void:
	for slot: int in _card_compass.keys():
		var gone: bool = not players.any(func(p: MapPlayer) -> bool: return p.slot == slot)
		if gone:
			var c: MapCompass = _card_compass[slot]
			var cc: Variant = c.get_meta(&"cache", null)
			(cc if cc != null else c).queue_free()
			_card_compass.erase(slot)
	if not on and _card_compass.is_empty():
		return
	var view := get_viewport().get_visible_rect().size
	for p in players:
		if not _is_mine(p.slot) or BotBrain.is_bot(int(_devices.get(p.slot, 0))):
			continue
		var chip := hud._chips_by_slot.get(p.slot) as Control
		if chip == null or not is_instance_valid(chip):
			continue
		var c: MapCompass = _card_compass.get(p.slot)
		if c == null:
			if not on:
				continue
			c = MapCompass.new(self)
			c.name = "Compass%d" % p.slot
			c.slot = p.slot  # (its rim in their colour)
			c.gather(map)
			hud.add_under_menus(CachedCanvas.new(c))
			_card_compass[p.slot] = c
		var cam := camera
		if split != null:
			for i in split.groups.size():
				if p in (split.groups[i] as Array):
					cam = split.camera_of(i)
		var r := Hud.card_rect(chip)
		c.set_small(clampf(chip.get_global_rect().size.x - 16.0, 140.0, 320.0), CARD_COMPASS_H)
		# flush on top of the card, its pins above it (flipped) - or in the top row of windows under it, pins below
		var tall := c.high + c.lane
		var x0 := r.get_center().x - c.wide * 0.5
		var up := r.get_center().y > view.y * 0.5
		c.flip = up
		c.position = Vector2(x0, r.position.y - tall if up else r.end.y).round()
		var shown := on and chip.is_visible_in_tree() and cam != null and is_instance_valid(cam)
		if cam != null and is_instance_valid(cam):
			var fwd := level_look(cam)
			c.follow(atan2(-fwd.x, -fwd.z), cam.global_position, shown, dt)
		else:
			c.follow(0.0, Vector3.ZERO, false, dt)


## Splitscreen: the colour of the player whose part of the screen `at` is in (the HUD plates' rims); null unsplit.
func _rim_at(at: Vector2) -> Variant:
	if split == null or not split.active:
		return null
	var i := split.view_at(at)
	if i < 0 or i >= split.groups.size() or (split.groups[i] as Array).is_empty() or not is_instance_valid(split.groups[i][0]):
		return null  # (the last: they've just dropped out)
	return Session.look_color(int((split.groups[i][0] as MapPlayer).color))


## The bottom tips (the button hints on the left, the fast-travel hold on the right): down in the very corners, the player
## cards just above them (Hud.set_floor). The hints are hidden on a phone held upright.
func _place_hints() -> void:
	if hud == null:
		return
	var menu_up: bool = _own != null and _own.menus.keys().any(func(s: int) -> bool: return _mini.is_local(s)) \
		or _mini.menus.keys().any(func(s: int) -> bool: return _mini.is_local(s))
	if _hint_plate != null:  # (and never under an open menu: its keys do other things meanwhile)
		var vs := get_viewport().get_visible_rect().size
		_hint_plate.visible = game == null and not menu_up and (not Session.phone_web() or vs.x > vs.y)
	if _travel_plate != null and is_instance_valid(_travel_plate):
		_travel_plate.modulate.a = 0.0 if menu_up else 1.0
	var view := get_viewport().get_visible_rect().size
	var floor_ := 0.0  # (how much of the bottom they take)
	for plate: Control in [_hint_plate, _travel_plate]:
		if plate == null or not is_instance_valid(plate):
			continue
		var lift := 0.0
		# (splitscreen: small enough to stay in the one window it's over; too small to read like that, it goes where
		# the two rows of windows meet, left of the minimap, instead)
		var k := 1.0
		if not hud.windows.is_empty():
			var box: Rect2 = hud.windows[-1]
			if plate == _hint_plate:
				for w: Rect2 in hud.windows:
					if w.position.x < 1.0 and w.end.y > view.y - 1.0:
						box = w
			k = minf((box.size.x - 24.0) / maxf(plate.size.x, 1.0), 1.0)
			if k < 0.7 and hud.windows.size() > 3:
				var left := hud.centre.position.x if hud.centre.has_area() else view.x * 0.5
				k = minf((left - 28.0) / maxf(plate.size.x, 1.0), 1.0)
				lift = plate.get_global_rect().end.y + float(plate.get_meta(&"lift", 0.0)) - (view.y * 0.5 + plate.size.y * k * 0.5)
		if not is_equal_approx(plate.scale.x, k):
			plate.pivot_offset = Vector2(plate.size.x if plate == _travel_plate else 0.0, plate.size.y)
			plate.scale = Vector2(k, k)
		if absf(lift - float(plate.get_meta(&"lift", 0.0))) > 0.5:
			plate.set_meta(&"lift", lift)
			plate.offset_top = -38.0 - lift
			plate.offset_bottom = -8.0 - lift
		# (behind an open menu they're only away for now: the cards don't hop about for that)
		var there := plate.visible if plate == _travel_plate else game == null and (not Session.phone_web() or view.x > view.y)
		if there and lift == 0.0 and not TouchPad.active():
			floor_ = maxf(floor_, plate.size.y * k + 8.0 + 6.0)
	hud.set_floor(floor_)
	hud.centre = minimap_rect()
	# what else floating cards and popups keep off: the small compasses, the minimap, the notices
	UiDodge.more = _card_compass_rects()
	for r: Rect2 in [hud.centre, hud.notices_rect()]:
		if r.has_area():
			UiDodge.more.append(r)
	UiDodge.calm = Vector2(view.x, view.y * 0.5) if hud.windows.size() > 2 else Vector2.INF


## Where the minimap goes in splitscreen: the middle of the screen, where the windows meet. Null with one view.
func _minimap_spot() -> Variant:
	return get_viewport().get_visible_rect().size * 0.5 if split != null and split.active else null


## This machine's views this frame, [camera, its frustum planes] each (the split's parts too): what MapPlayer looks at
## to skip posing figures no one can see. Worked out once a frame.
var _views_frame := -1
var _views: Array = []

func view_cameras() -> Array:
	var f := Engine.get_process_frames()
	if f == _views_frame:
		return _views
	_views_frame = f
	_views = []
	var n := split.cells.size() if split != null and split.active else 1
	for i in n:
		var c: Camera3D = split.camera_of(i) if split != null else camera
		if c != null and is_instance_valid(c) and c.is_inside_tree() and not _views.any(func(v: Array) -> bool: return v[0] == c):
			_views.append([c, c.get_frustum()])
	return _views


## A jolt of the camera (a boss's slam, an arena shutting): presentation only.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## The full map's island pictures, made ahead a little each frame (MapScreen.warm) so opening it doesn't freeze.
var _isles_warm := true
const ISLES_WARM_USEC := 1500


func _process(delta: float) -> void:
	_portal_present(delta)
	if hud != null:
		hud.set_stacks(players if game == null else [])
	if ArrivalMovie.on():
		ArrivalMovie.step(_opening_wait or _opening_t > 0.35 or Loading.busy(), get_node_or_null("ShaderTail") == null)
	if visitors != null and _opening_t <= 0.0 and not _opening_wait and not Loading.busy():
		visitors.present(delta)
		if sanctuary != null:
			sanctuary.present(delta)
	if not _isles_warm and _opening_t <= 0.0 and not _leaving:
		if not Session.phone_web():
			_isles_warm = MapScreen.warm(ISLES_WARM_USEC)
		elif Engine.get_process_frames() % 3 == 0:  # (a phone has no time to spare each frame: a row now and then)
			_isles_warm = MapScreen.warm(0)
	_area_title(delta)
	_place_hints()
	if compass != null and camera != null:  # (an island's compass: not in a level's part, a party game, a cinematic, nor over a menu)
		var fwd := level_look(camera)
		var compass_on := _opening_t <= 0.0 and not InputHub.map_open and _menu == null and not _paused \
			and game == null and _beam == Beam.NONE
		var parted := split != null and split.active  # (splitscreen: each player's own small one over their card instead)
		compass.split_off = parted and compass_on
		compass.follow(atan2(-fwd.x, -fwd.z), camera.global_position, compass_on and not parted, delta)
		_card_compasses(compass_on and parted, delta)
	if minimap != null and camera != null:
		var mine: Array = players.filter(func(p: MapPlayer) -> bool: return _is_mine(p.slot))
		minimap.follow(level_look(camera), mine, _minimap_spot(), bool(Session.settings.get("minimap", true))
			and _opening_t <= 0.0 and not InputHub.map_open and not in_section() and game == null and _beam == Beam.NONE, delta)
	if camera != null:
		_shake = maxf(_shake - delta * 30.0, 0.0)
		var k := _shake * 0.006
		camera.h_offset = (_shake_rng.randf_range(-k, k) if k > 0.0 else 0.0)
		camera.v_offset = (_shake_rng.randf_range(-k, k) if k > 0.0 else 0.0)
	if lenses == null and ((hud != null and game == null) or (game != null and game.open)):  # (an open party arena: lenses too)
		lenses = MapLens.new(self)
		add_child(lenses)
	if lenses != null:
		lenses.step(delta)
	if underwater == null and map != null and camera != null:  # (a camera under the sea or a pool: the underwater look)
		underwater = MapUnderwater.new(self)
		add_child(underwater)
	if underwater != null:
		underwater.step(delta)
	if water_fx == null and map != null:
		water_fx = MapWaterFx.new(self)
		add_child(water_fx)
	if water_fx != null:
		water_fx.step(delta)
	if enemies != null:
		enemies.present(delta)  # (the enemies' pictures turned to this machine's camera, the bosses' models posed)
		if arenas != null:
			arenas.present(camera)  # (an arena's wall the camera looks in through isn't drawn)
	if props != null:
		props.present(delta)
	if carry != null:
		carry.present(delta)
	_spin_coins()
	_net_controls_step()  # (online: this machine's own Controls page, over the game)
	if _net_bots == null:
		_net_bots = NetBots.new(self)
	_net_bots.step(delta)  # (...and its own Bots page)
	if _bank_label != null:
		_bank_label.text = "%d" % team_coins()
	_tally_t -= delta
	if _tally_t <= 0.0:  # (counted through the whole save: ten times a second, not every frame)
		_tally_t = 0.1
		_tally_finds()
	if _seed_icon != null and _seed_icon.has_meta(&"key") and Engine.get_process_frames() % 20 == 0:
		var key := str(_seed_icon.get_meta(&"key"))  # (the seed's 3D model picture, once IconStudio has drawn it)
		var t := Hud.model_icon(key, key)
		if t != _seed_icon.texture:
			_seed_icon.texture = t
		if not Styles.models("hud") or IconStudio.icon("model|" + key) != null:
			_seed_icon.remove_meta(&"key")
	for c in _chests:  # an opened chest's lid pops up, tips and fades, then the chest pops away (presentation)
		if float(c.lid_t) < 0.0:
			continue
		c.lid_t += delta
		var k := clampf(float(c.lid_t) / 0.6, 0.0, 1.0)
		if c.model != null and is_instance_valid(c.model):
			(c.model as BossModel).play("open", delta)  # (the model's lid swings up on its hinge)
		var lid: Sprite3D = c.lid
		var rest := (22 - int(Vfx.data().get("chest_lid", 9)) * 0.5) * MapBuilder.CHEST_PX * MapBuilder.CHEST_STRETCH
		lid.position.y = rest + DetMath.sin(k * PI * 0.5) * 0.9
		lid.rotation.z = -0.9 * k
		lid.modulate.a = 1.0 - k * k
		var gone := clampf((float(c.lid_t) - 0.5) / 0.35, 0.0, 1.0)
		var holder: Node3D = c.node
		holder.scale = Vector3.ONE * (1.0 - 0.6 * gone)
		if gone > 0.0 and not c.get("poofed", false):
			c.poofed = true
			Vfx.spawn("poof", holder.global_position + Vector3(0, 0.3, 0))
		if k >= 1.0 and gone >= 1.0:
			holder.visible = false
			c.lid_t = -1.0
	if not players.is_empty() and players[0].rig != null and RigModel.watch(delta):
		for p in players:
			p.use_rig(false)
		if enemies != null:
			enemies.set_models(false)
		_props_models(false)
		hud.flash("Pixel players on: the 3D ones were slow here (Settings: Player models)", 3.0)


## A setting changed on the map: Models swaps players and enemies between 3D models and sprites, Art redraws
## the ground, the props, the billboards and the figures in the other style - there and then. (3D hats follow
## by themselves: MapPlayer._place_hat looks every frame.)
func _on_setting_changed(key: String) -> void:
	if key.ends_with("_style") and key != "art_style":  # (one part's style: its models, and its sprites redrawn)
		_on_setting_changed("models")
		Art.forget_frames()
		Art.refresh_tree(self)
		if hud != null:
			hud.roster_cards(Session.roster)
			for p in players:
				hud.refresh_roster_card(p.slot, p.powers)
		return
	match key:
		"models":
			for p in players:
				p.use_rig(Styles.models("players"))
			if enemies != null:
				enemies.set_models(Styles.models("enemies"))
			_props_models(RigModel.wanted())
		"art_style":
			var old: StandardMaterial3D = MapBuilder._atlas_mat
			var old_ao: StandardMaterial3D = MapBuilder._atlas_ao  # (the terrain's, with its baked shade)
			var fresh := MapBuilder.atlas_material()
			var fresh_ao := MapBuilder.atlas_ao_material()
			var stack: Array[Node] = [self]
			var restyled := {}
			while not stack.is_empty():
				var n: Node = stack.pop_back()
				stack.append_array(n.get_children())
				if n is MeshInstance3D and old != null and (n as MeshInstance3D).material_override == old:
					(n as MeshInstance3D).material_override = fresh
				elif n is MeshInstance3D and old_ao != null and (n as MeshInstance3D).material_override == old_ao:
					(n as MeshInstance3D).material_override = fresh_ao
				if n is MeshInstance3D:  # (the blended ground's: its tiles from the new style's atlas)
					var mi := n as MeshInstance3D
					var mats: Array[Material] = [mi.material_override]
					if mi.mesh != null:
						for k in mi.mesh.get_surface_count():
							mats.append(mi.mesh.surface_get_material(k))
					for mt in mats:
						if MapBuilder.is_terrain_material(mt) and not restyled.has(mt):
							restyled[mt] = true
							MapBuilder.restyle_terrain_material(mt as ShaderMaterial)
			Art.refresh_tree(self)
			for p in players:
				if p.rig == null:
					p.sprite.sprite_frames = SpriteLibrary.map_frames()
				p.set_color(p.color)
				if p.rig != null:  # (its outlines follow the style)
					p.use_rig(false)
					p.use_rig(true)
			_props_models(RigModel.wanted())  # (the level pieces: 3D models with Everything else on 3D, else billboards)


## The pets, guides, helper, cages, signs and mounts: models, or back to their billboards.
func _props_models(on: bool) -> void:
	for c in _chests:
		MapBuilder.chest_model(c, on and Styles.models("items"))
	for c in _coins:
		if _coinish(c):
			MapBuilder.coin_model(c.node, on and Styles.models("items"))
	for c in _crowns:
		if is_instance_valid(c.node):
			MapBuilder.crown_look(c.node, int(c.hat), on and Styles.models("items"))
	if props != null:
		props.set_models(on)
	if followers != null:
		followers.set_models(on and Styles.models("pets"))


## Someone changed their hat, trail or look (the inventory, the shop): show it.
func on_cosmetics_changed(slot: int) -> void:
	_perks_due = true
	for t in twins.all:
		if t.slot == slot:
			t.set_hat(Session.hat_of(slot))
			t.set_trail(Session.trail_of(slot))
			if t.costume != Session.costume_of(slot):
				t.set_costume(Session.costume_of(slot))
			t.set_color(Session.color_index_of(slot))
	for p in players:
		if p.slot == slot:
			p.set_hat(Session.hat_of(slot))
			p.set_trail(Session.trail_of(slot))
			p.tag.text = Session.tag_of(slot)
			if p.costume != Session.costume_of(slot):
				p.set_costume(Session.costume_of(slot))
			if followers != null:
				followers.rebuild(p)
			# (always, not only when the number changes: every look of your own is the same colour number, so going
			# from one saved look to another left the name tag and the card in the old colour)
			var c := Session.color_index_of(slot)
			p.set_color(c)
			hud.recolor_card(slot, c)
			return


# ============================================================================
# Tick
# ============================================================================

func _physics_process(dt: float) -> void:
	_t += dt
	if lockstep != null and not _lockstep_ready():
		return
	var t0 := Time.get_ticks_usec() if World.laps_on else 0
	_step(dt)
	if World.laps_on:
		step_usec += Time.get_ticks_usec() - t0


## Online: the map has loaded and drawn (Loading, or at once headless): the host starts everyone together.
func report_loaded() -> bool:
	if in_section():
		return true  # (the level reported for its round)
	if lockstep == null or lockstep != Net.lockstep:
		return false  # (not this machine's running round: an old scene still on its way out)
	if not _reported:
		_reported = true
		Net.round_loaded()
	return true


var _reported := false
static var step_usec := 0  # (perf_probe: the island's own step, summed while World.laps_on)


func _step(dt: float) -> void:
	tick += 1
	if lockstep != null:
		var corr := Net.correction_for(tick)
		if not corr.is_empty():
			_apply_correction(corr[0], corr[1])
		for ev: Dictionary in Net.events_at(tick):  # (drop-ins, bots: on every machine on this tick)
			RosterEvents.apply(self, ev)
			if _net_bots != null:
				_net_bots.refresh()
	_tick(dt)
	if lockstep != null:
		_snap_bodies()
		if _trace():
			for p in players:  # (debug: `--trace3d` / ?trace3d, every player every tick, to find a desync's tick)
				var at := p.global_position * SNAP
				print("TR3 %d %d %d %d %d %d %d" % [tick, p.slot, roundi(at.x), roundi(at.y), roundi(at.z), int(p.grounded()),
					p.get_collision_exceptions().size()])
		if tick % Net.CORR_EVERY == 0:
			Net.correction_point(tick, _correction_values())
		lockstep.simulated(tick, state_values)
	if _level_end != NOT_OVER:
		_end_level()
	if not _section_exit.is_empty():
		_section_t -= dt
		if _section_t <= 0.0:
			var w: Node = section.get("world")
			if is_instance_valid(w):
				w.end_section(_section_exit)  # (frees this map)


## Online, as in a level (World._snap_bodies): the players onto a fine grid after every tick, and the
## host's word on where they are every Net.CORR_EVERY ticks. The browser build and the download can
## round a 3D physics contact one bit apart (a foot on a ledge's edge), and one bit grows: a jump that
## happens on one machine and not the other.
const SNAP := 4096.0     # grid steps per map unit (about a quarter of a millimetre)
const CORR_MAX_STEPS := 512  # (an eighth of a unit: a contact the two builds round apart - a landing, a block's corner - can
							 # send one a little way off before the next correction; anything further is a real desync)


static var _trace_on := -1


static func _trace() -> bool:
	if _trace_on < 0:
		_trace_on = int("--trace3d" in OS.get_cmdline_user_args())
		if OS.has_feature("web") and DisplayServer.get_name() != "headless":
			_trace_on = maxi(_trace_on, int(str(JavaScriptBridge.eval("location.search", true)).find("trace3d") >= 0))
	return _trace_on == 1


func _snap_bodies() -> void:
	var vs := SNAP / Net.TICK_HZ
	for p in bodies():
		p.global_position = (p.global_position * SNAP).round() / SNAP
		p.velocity = (p.velocity * vs).round() / vs
		p.last_safe = (p.last_safe * SNAP).round() / SNAP


func _correction_values() -> PackedInt32Array:
	var out := PackedInt32Array()
	var vs := SNAP / Net.TICK_HZ
	for p in bodies():
		var at := p.global_position
		out.append_array([p.body_key(), roundi(at.x * SNAP), roundi(at.y * SNAP), roundi(at.z * SNAP), roundi(p.velocity.x * vs),
			roundi(p.velocity.y * vs), roundi(p.velocity.z * vs)])
	out.append(-1)
	return out


func _apply_correction(mine: PackedInt32Array, host: PackedInt32Array) -> void:
	if mine.size() != host.size():
		return  # (not even the same players: a real desync)
	var vs := SNAP / Net.TICK_HZ
	var k := 0
	while k + 7 <= mine.size() and mine[k] != -1:
		if host[k] != mine[k]:
			return
		var slot := mine[k]
		var d: Array = []
		var any := false
		for i in 6:
			var v := host[k + 1 + i] - mine[k + 1 + i]
			if absi(v) > CORR_MAX_STEPS:
				d = []
				any = false
				break
			any = any or v != 0
			d.append(float(v))
		k += 7
		if not any:
			continue
		for p in bodies():
			if p.body_key() == slot:
				p.global_position += Vector3(d[0], d[1], d[2]) / SNAP
				p.velocity += Vector3(d[3], d[4], d[5]) / vs


## Online: send this machine's inputs, then say whether every slot's frame for
## the next tick is here (the physics server waits too, like World does).
func _lockstep_ready() -> bool:
	lockstep.produce(tick)
	Net.pace(tick)  # (how fast the next ticks come: a few of everyone's frames kept in hand)
	if not lockstep.has_tick(tick + 1):
		Net.pump()  # (a frame may have come in since the network was last read)
	if not lockstep.has_tick(tick + 1):
		PhysicsServer3D.set_active(false)
		lockstep.stalled()
		_waiting += 1
		if _waiting % 30 == 0:
			hud.flash("Waiting for other players...", 0.6)
		return false
	lockstep.ran()
	_waiting = 0
	PhysicsServer3D.set_active(true)
	return true


func _exit_tree() -> void:
	ArrivalMovie.stop()
	Styles.swap_eyes = PackedVector3Array()
	UiDodge.more.clear()
	UiDodge.calm = Vector2.INF
	MapPlayer.weapon_hook = Callable()  # (static: nothing may still point into this map once it's gone)
	MapStacking.lock_hook = Callable()
	MapPlayer.water_hook = Callable()
	if MapCave.current == cave:
		MapCave.current = null
	MapPlayer.grip_hook = Callable()
	MapPlayer.safe_hook = Callable()
	if Net.bot_reader == Callable(self, &"_think_for"):
		Net.bot_reader = Callable()
	_capture_mouse(false)
	if lockstep != null:
		PhysicsServer3D.set_active(true)


## A keyboard player's mouse turns the camera. Online each machine has its own camera, turned by its
## own players; the turn goes out with their input (InputFrame.yaw), so the stick moves them alike everywhere.
func _mouse_camera() -> bool:
	if Session.mouse_freed:
		return false  # (let go for the Windows key / another window: till a click back in)
	if (input_provider.is_valid() and lockstep == null) or players.is_empty() or _menu != null or _paused \
			or _leaving or _opening_t > 0.0 or _beam != Beam.NONE or not _dive.is_empty() or not _door.is_empty() or not _pop.is_empty():
		return false
	for slot in cam_slots():
		if Bindings.is_keyboard(int(_devices.get(slot, 0))) and not _in_a_menu(slot):
			return true
	return false


## A menu of theirs is open (the small ones, their own full one online, or the Controls page here).
func _in_a_menu(slot: int) -> bool:
	return _mini.is_open(slot) or (_own != null and _own.is_open(slot)) or _net_rebind != null


## The players steering the camera, from Settings (P1 to P4): any of them can, together.
## The keyboard player's mouse and each pad player's right stick all turn the same camera.
## It's this machine's own players, counted from its first (Settings' P1 is the first one here), bots left out.
func _slot_of_device(device: int) -> int:
	for slot: int in _devices:
		if int(_devices[slot]) == device and _is_mine(slot):
			return slot
	return -1


func cam_slots() -> Array[int]:
	var out: Array[int] = []
	var n := 0
	for p in players:
		if BotBrain.is_bot(int(_devices.get(p.slot, 0))) or not _is_mine(p.slot):
			continue
		var k := n  # (the people, not the bots: Settings' P1 is the first of them, whatever their number)
		n += 1
		if k < 4 and bool(Session.settings.get("cam_p%d" % (k + 1), k == 0)):
			out.append(p.slot)
	return out


## Is this player on this machine? (Always, in local play.)
func _is_mine(slot: int) -> bool:
	return lockstep == null or Net.slot_is_mine(slot)


## An open party arena's camera takes in others this close to this screen's people (flat distance).
const OPEN_NEAR := 12.0


## Who this machine's camera follows: its own players (online, everyone has their own screen).
func _framed() -> Array[MapPlayer]:
	var out: Array[MapPlayer] = []
	if game != null:  # (a party game: everyone still in it, bots too - they're who you're fighting)
		for p in players:
			if not p.out:
				out.append(p)
		if out.is_empty():
			return players
		if game.open:  # (an open arena, as the islands: this screen's people, and whoever's near them; the rest get lenses)
			var people: Array[MapPlayer] = []
			for p in out:
				if (lockstep == null or _is_mine(p.slot)) and not p.bubble and not BotBrain.is_bot(int(_devices.get(p.slot, 0))):
					people.append(p)
			if not people.is_empty():
				var near: Array[MapPlayer] = []
				for p in out:
					if people.has(p) or people.any(func(q: MapPlayer) -> bool:
							return Vector2(p.global_position.x - q.global_position.x, p.global_position.z - q.global_position.z).length() < OPEN_NEAR):
						near.append(p)
				return near
		return out
	for p in players:
		if (lockstep == null or _is_mine(p.slot)) and not p.out and (not p.bubble or players.all(
				func(q: MapPlayer) -> bool: return q.bubble or q.out)):
			out.append(p)
	if out.is_empty():
		out = players
	# bots never pull the camera away from a person (as in a level)
	var people: Array[MapPlayer] = []
	for p in out:
		if not BotBrain.is_bot(int(_devices.get(p.slot, 0))):
			people.append(p)
	return people if not people.is_empty() else out


func _stick_camera(dt: float) -> void:
	if (input_provider.is_valid() and lockstep == null) or _menu != null or _paused or _leaving or _opening_t > 0.0:
		return
	var turners := cam_slots()
	for p in players:  # (splitscreen: anyone with a view of their own turns it, whatever the camera setting)
		if split != null and split.owns_view(p.slot) and not turners.has(p.slot) and _is_mine(p.slot) and not BotBrain.is_bot(int(_devices.get(p.slot, 0))):
			turners.append(p.slot)
	for slot in turners:
		var d := int(_devices.get(slot, -1))
		if Bindings.is_keyboard(d) or _in_a_menu(slot) or WheelInput.is_open(d):
			continue  # (a wheel open: the camera holds still behind it)
		var look := InputHub.shaped(InputHub.raw_stick(d, true), InputHub.deadzone(true, false))
		var x := look.x
		var y := look.y
		_turn(slot, -x * STICK_TURN * dt)
		_tilt(slot, y * STICK_TURN * 0.6 * dt)
		if absf(x) > 0.1 or absf(y) > 0.1:
			_look_t = 0.0


## `slot` turns the camera by `d` radians: their own view in splitscreen (MapSplit.turn), else the map camera.
func _turn(slot: int, d: float) -> void:
	if split != null and slot >= 0 and split.turn(slot, d):
		return
	cam_yaw = wrapf(cam_yaw + d, -PI, PI)


## `slot` tilts the camera up or down by `d`: their own view in splitscreen (MapSplit.tilt), else the map camera.
func _tilt(slot, d: float) -> void:
	var low := LOOK_UP_MIN if game == null or game.open else PITCH_MIN
	if split != null and slot >= 0 and split.tilt(slot, d, low, PITCH_MAX):
		return
	cam_pitch = clampf(cam_pitch + d, low, PITCH_MAX)


## The way round `slot` sees the island: the map camera's, plus their own view's turn in splitscreen.
func yaw_of(slot: int) -> float:
	return wrapf(cam_yaw + (split.yaw_delta(slot) if split != null else 0.0), -PI, PI)


func _capture_mouse(on: bool) -> void:
	if Session.mouse_look == on:
		return
	Session.mouse_look = on
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on and not Session.phone_web() else Input.MOUSE_MODE_VISIBLE


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Session.mouse_look and not InputHub.map_open:
		look_around((event as InputEventMouseMotion).relative)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if InputHub.map_open:
		return  # (the map has the keys: - and + zoom it, not the island behind)
	if k != null and k.pressed and not k.echo and k.keycode == KEY_M and open_map():
		get_viewport().set_input_as_handled()
		return
	if StageCamera.zoom_key(event, self):  # (- / +: the camera zoom, without opening Graphics)
		get_viewport().set_input_as_handled()


## The full map of every island (M, or Map in the pause menu). False: not from here (a level's part, a party game).
func open_map() -> bool:
	if not section.is_empty() or game != null or _leaving or _beam != Beam.NONE or not MapScreen.LAYOUT.has(str(map.path)) \
			or get_node_or_null("MapScreen") != null:
		return false
	var ms := MapScreen.new(self)
	ms.name = "MapScreen"
	add_child(ms)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and get_node_or_null("MapScreen") == null and StageCamera.zoom_key(event, self):
		get_viewport().set_input_as_handled()  # (the mouse wheel: the same)


func look_around(moved: Vector2) -> void:
	var by := -1  # (the mouse is the keyboard player's: their own view, in splitscreen)
	for p in players:
		if Bindings.is_keyboard(int(_devices.get(p.slot, -1))) and _is_mine(p.slot):
			by = p.slot
			break
	if WheelInput.is_open(InputHub.KB_A):
		return  # (the mouse is aiming the wheel, not the camera)
	_turn(by, -moved.x * MOUSE_TURN)
	_tilt(by, moved.y * MOUSE_TURN)
	if moved.length() > 0.5:
		_look_t = 0.0


## The course camera's way on, from the map (its camera_dir, else from the Start toward the goal flag), or NAN
## for the free camera. Yaw 0 looks north (the camera south of the group).
func _course_yaw() -> float:
	var mode := map.camera_mode()
	if mode == "free" or (mode == "" and not in_section()):
		return NAN
	if map.camera_dir() >= 0:
		return wrapf(-deg_to_rad(float(map.camera_dir())), -PI, PI)  # (east = 90: the camera west of the group)
	var from := map.cell_top(map.node_cell(map.node("start"))) if not map.node("start").is_empty() else Vector3.ZERO
	for e: Dictionary in map.entities:
		if str(e.get("type", "")) in ["goal", "goal_interact"]:
			var v := map.cell_top(map.node_cell(e)) - from
			if Vector2(v.x, v.z).length() > 0.5:
				var yaw := atan2(-v.x, -v.z)
				return wrapf(roundf(yaw / (PI / 4.0)) * (PI / 4.0), -PI, PI)  # (to the nearest eighth: tidy)
	return 0.0


## The course camera, each tick: it starts facing the way on, then turns all the way round with the stick or
## mouse and stays where it's left (only its tilt keeps to the course camera's range).
func _course_camera(_dt: float, snap: bool) -> void:
	if snap:
		cam_yaw = course_yaw
		cam_pitch = deg_to_rad(float(map.extra.get("camera_pitch", rad_to_deg(COURSE_PITCH))))  # (a party arena: lower, side-on)
		_look_t = 0.0
		return
	cam_pitch = clampf(cam_pitch, COURSE_PITCH_MIN, COURSE_PITCH_MAX)


func _on_desync(t: int) -> void:
	hud.flash("DESYNC at tick %d - see the log" % t, 3.0)


## Map state compared across machines every Lockstep.HASH_EVERY ticks.
func state_values() -> PackedFloat64Array:
	var used := 0
	for blk in _blocks:
		used += int(blk.used)
	var v := PackedFloat64Array([tick, int(_paused), _pause_by, _pause_sel, int(_leaving), used, _coins.size(), _opening_t, _travel_t,
		Session.next_powers.size(), Session.map_powers.size(), Session.house_used.size(), _interactives.size(),
		int(not _section_exit.is_empty()), _section_t, _game_results_t])  # (a section's way out: when everyone leaves)
	if _own != null:
		v.append_array(_own.state())
	if arenas != null:
		v.append_array(arenas.state())
	if game != null:
		v.append_array(game.state_values())
		var mgv := PackedFloat64Array()
		game.mg.state_values(mgv)
		v.append_array(mgv)
	if mounts != null:
		v.append_array(mounts.state())
	if bubbles != null:
		v.append_array(bubbles.state_values())
	for p in players:
		v.append_array(PackedFloat64Array([p.mount.hash(), p.flutter_t, p.star_t, int(p.star_seen)]))
	for interactive in _interactives:
		v.append_array(PackedFloat64Array([interactive.position.x, interactive.position.y, interactive.position.z,
			interactive.cooldown, interactive.timer, interactive.active]))
	for p in players:
		var at := p.global_position
		v.append_array(PackedFloat64Array([p.slot, at.x, at.y, at.z, p.velocity.x, p.velocity.y, p.velocity.z,
			int(p.grounded()), int(p.was_on_floor), p.coyote_t, p.buffer_t, p.bounce_t, p.mode, p.mode_t,
			p.roll_dir.x, p.roll_dir.y, p.roll_dir.z, p.jumps_used, p.jump_chain, p.chain_t, p.powers.size(),
			p.stack_sync, p.busy_t * 2 + int(p.busy_on), p.sync_wait[0] + p.sync_wait[2] * 16 + int(p.sync_roll) * 256, p.ground_up.x, p.ground_up.y, p.ground_up.z]))
		for power in p.powers:
			v.append(float(str(power).hash()))
		v.append_array(PackedFloat64Array([
			p.climb_from.x, p.climb_from.y, p.climb_from.z, p.climb_t, p.climb_dur,
			p.carrier.slot if p.carrier != null else -1, p.carried.slot if p.carried != null else -1,
			p.grab_cd, p.pickup_cd, p.grab_t, p.throw_t, int(p.thrown), int(p.cutting),
			p.pound, p.pound_t, p.pound_impact_t, int(p.hard_land), p.land_t, int(p.air_roll), p.spin_t, p.spin_cd,
			p.face_dir.x, p.face_dir.y, p.face_dir.z, p.wall_normal.x, p.wall_normal.z, p.wall_away.x, p.wall_away.z,
			p.wall_t, p.wall_lock, p.kicked_away.x, p.kicked_away.z, p.spin_age, p.roll_jump_t, p.pound_land_t,
			int(p.pound_run), int(p.pound_jump_armed), p.bonk_t, int(p.spin_hold), int(p.stun_on_land), p.invuln,
			p.last_safe.x, p.last_safe.y, p.last_safe.z, int(p.splashed), int(p.in_water), int(p.surfaced),
			int(p.dashed), p.dash_t, p.dash_dir.x, p.dash_dir.z, p.jet_fuel, p.held_item, p.lift_t, p.catch_t, p.luck_n, p.skill_n[0], p.skill_n[1], p.skill_n[2], p.skill_n[3], p.guard_t]))
	v.append_array(twins.state_values())
	v.append_array(enemies.state_values())
	if faith != null:
		v.append_array(faith.state_values())
	v.append_array(weapons.state_values())
	if carry != null:
		v.append_array(carry.state_values())
	v.append_array(things.state_values())
	v.append_array(visitors.state_values())
	if digs != null:
		v.append_array(digs.state_values())
	if sanctuary != null:
		v.append_array(sanctuary.state_values())
	if grounds != null:
		v.append_array(grounds.state_values())
	return v


func _tick(dt: float) -> void:
	if World.laps_on:
		World.lap_start()
	InputHub.in_play = _menu == null and not _paused
	InputHub.in_map = true
	InputHub.menu_devices = _mini.devices()
	if _own == null:
		_own = OwnMenus.new(self)
	InputHub.menu_devices.merge(_own.devices())
	_capture_mouse(_mouse_camera())
	_stick_camera(dt)
	for p in players:
		var bot := BotBrain.is_bot(int(_devices.get(p.slot, 0)))
		if bot and lockstep == null:  # (online the host thinks for them, and their presses come like anyone's)
			var think := BotBrain.think_map(p, self)
			p.input = InputFrame.make(_provided_prev.get(p.slot, 0), think.x, think.y, int(think.z))
			_provided_prev[p.slot] = p.input.held
		elif input_provider.is_valid():
			var raw: Vector3 = input_provider.call(p.slot, tick)
			p.input = InputFrame.make(_provided_prev.get(p.slot, 0), raw.x, raw.y, int(raw.z))
			_provided_prev[p.slot] = p.input.held
		else:
			p.input = _hub.poll(_devices[p.slot])
		if lockstep != null:
			p.input.yaw = lockstep.yaw_for(int(_wire.get(p.slot, p.slot)), tick)  # (their own machine's camera, as it was when they pressed)
		elif not bot:
			p.input.yaw = yaw_of(p.slot)  # (their own view's way round, in splitscreen)
		if bot:
			BotBrain.act_map(p, self)  # (a warp, a climb, a turn to throw: on every machine on the same tick)
	if World.laps_on:
		World._lap("input + bots")
	WheelInput.on = game == null  # (a party game's gear is its own: Laser Tag's blasters)
	if _menu == null and not _paused:
		for p in players:
			if p.input.swap >= WheelInput.DANCE_BASE:  # (the dance wheel's pick)
				p.start_dance(WheelInput.DANCES[mini(p.input.swap - WheelInput.DANCE_BASE, WheelInput.DANCES.size() - 1)])
			elif p.input.swap > 0:  # (the power-up wheel's)
				wheel_swap(p, p.input.swap - 1)
	PowerWheel.sync(self, _wheels)
	if _leaving:
		return
	if _tick_results(dt):
		return
	if lockstep != null or (_menu == null and not _paused):
		_own.step()  # (each player's own house game or shop, and online their full inventory: they stand still, everyone else plays on; first, so its presses are its own)
	if _menu == null and not _paused and _opening_t <= 0.0 and _beam == Beam.NONE and _dive.is_empty() and _door.is_empty() and _pop.is_empty():
		_mini.tick(dt)  # (opens them, steers them, and stops the players who have one open)
	elif not _mini.menus.is_empty():
		_mini.close_all()
	if _mini.everyone_in_one():
		_place_card(dt)
		return  # (offline, everyone's in a little menu: the island waits for them)
	if _menu == null and not _paused and _opening_t <= 0.0:
		BotBrain.map_signals(self, dt)
	if game != null:
		twins.none()
	for p in players:
		if _beam == Beam.NONE and _dive.is_empty() and _door.is_empty() and _pop.is_empty() and not _opening_wait:
			twins.take(p)
		if p.set_powers(Session.map_powers_for(p.slot)):
			hud.refresh_roster_card(p.slot, p.powers)
		_tick_star(p, dt)
	if _beam != Beam.NONE:
		_tick_beam(dt)
		return
	if not _dive.is_empty():
		_tick_dive(dt)
		return
	if not _door.is_empty():
		_tick_door(dt)
		return
	if not _pop.is_empty():
		_tick_pop(dt)
		return
	if faith != null and faith.hold > 0.0:
		faith.hold_tick(dt)  # (a verse found, a sin done: everyone holds still a moment while it's read aloud)
		return
	if _opening_wait:
		for p in players:
			p.input = InputFrame.empty()  # (held still behind the screen, as during the opening)
		if not Loading.busy():
			_opening_wait = false
			_start_opening()
	if _opening_t > 0.0:
		_tick_opening(dt)
	_drop_ins()
	if _menu != null:
		_menu_input()
		_place_card(dt)  # (clear of the menu's panel)
		return
	if _paused:
		_pause_input()
		_place_card(dt)
		return
	for p in players:
		if p.input.just(InputFrame.PAUSE):
			_open_pause(p.slot)
			return
	if faith != null and faith.judgment != null and faith.judgment.active():
		faith.judgment.step(dt)  # (before the Great White Throne: the story's end plays; nobody walks off)
		return

	for p in players:
		if game == null and p.input.just(InputFrame.STORAGE) and mini_can_open(p, "inv"):  # (any time: running, jumping)
			_open_menu(MapMenus.Inventory.new(self, p.slot))
			return

	if sanctuary != null:
		sanctuary.tick(dt)  # (Grab by a pet says hello)
	visitors.tick(dt)  # (first: Grab at the travelling shop's cart is its own)
	var grab_used := {}
	for p in players:
		var mine: bool = game == null and not p.bubble and not p.out and p.warp_t <= 0.0 and (carry == null or carry.held_by(p).is_empty())
		var asks := StackSync.drive(p, _devices) if mine else 0
		if not mine:
			p.stack_drive = false
			p.stack_hold = -1
		if p.stack_drive:
			if p.input.is_held(InputFrame.GRAB):
				grab_used[p.slot] = true  # (a pad's RB held here is for the stack, not fast travel)
			var spot := _node_under(p) if asks == 1 and grab_enters(int(_devices.get(p.slot, InputHub.KB_A))) and MapStacking.bottom_of(p).grounded() else {}
			if not spot.is_empty() and str(spot.get("type", "")) != "start":
				_activate(spot, p)  # (the stack's stood on a level: Grab starts it, as ever)
				return
			if asks != 0:
				MapStacking.drive_grab(p, asks, players, _devices)
			continue
		if not p.input.just(InputFrame.GRAB) or p.bubble or p.out or p.warp_t > 0.0:
			continue
		if carry != null:
			carry.ready_catch(p)  # (a prop thrown at you right now: caught)
		var device := int(_devices.get(p.slot, InputHub.KB_A))
		var moving := Vector2(p.input.move_x, p.input.move_y).length() > 0.2
		var n := _node_under(p) if grab_enters(device) and p.grounded() else {}
		if not n.is_empty() and str(n.get("type", "")) != "start":
			_activate(n, p)
			return
		if game != null and game.on_grab(p):
			grab_used[p.slot] = true  # (a ball game: picked up, thrown or passed the ball)
			continue
		if carry != null and carry.on_grab(p):
			grab_used[p.slot] = true  # (threw the prop over your head)
			continue
		if carry != null and p.mode == MapPlayer.Mode.CROUCH and carry.pet_pickup(p):
			grab_used[p.slot] = true  # (crouched by your pets: one hops up into your arms)
			continue
		if mounts != null and (p.mount != "" or p.carried == null) and mounts.on_grab(p):
			grab_used[p.slot] = true  # (climbed on or hopped off a mount)
			continue
		var had := p.carried
		var picked := MapStacking.on_grab(p, players)
		if had == null and p.carried != null and game == null:
			StackSync.grabbed(p.carried, p, _devices, weapons.pvp_on() and not _pound_allies(p, p.carried))
		var has_target := picked or carry != null and carry.try_pickup(p)
		if has_target or Bindings.is_keyboard(device) or moving:
			grab_used[p.slot] = true

	if _tick_travel(dt, grab_used):
		return

	# RT enters a location on pads; in the air it remains the ground-pound action.
	for p in players:
		var device := int(_devices.get(p.slot, InputHub.KB_A))
		if not grab_enters(device) and p.input.just(InputFrame.POUND) and p.grounded():
			var n := _node_under(p)
			if not n.is_empty():
				_activate(n, p)
				if _leaving:
					return
				if _menu != null:
					return

	if arenas != null:
		arenas.tick(dt)  # (someone walked into a boss arena: its walls, its intro)
		if arenas.holding():
			for p in players:
				p.input = InputFrame.empty()  # held still while the boss is introduced
	if bubbles != null:
		bubbles.tick(dt)  # (the bubbles fly and pop; the players in them don't walk)
	if World.laps_on:
		World._lap("menus, travel, arenas, bubbles")
	if collide == null or game != null and collide.blocks == null:  # (an island, an arena, a level's section: MapCollide)
		collide = MapCollide.new(self, game.blocks if game != null else null, game == null or map.has_relief())  # (an open arena: its hills too)
	if collide != null:
		collide.adopt()
		collide.carry = carry
	StackSync.finish(players, _devices)
	StackSync.tick(players, tick)  # (who's in step on each stack: before anyone moves)
	for p in players:
		if p.bubble or p.out:
			p.stand_up()
			continue
		p.step(dt, walk_dir(p, p.input))
		if out_of_bounds(p):
			_splash(p)  # (the sea; a pool only below its floor)
	StackSync.after(players)
	twins.step(dt)
	if World.laps_on:
		World._lap("players step")
	if grounds != null:
		grounds.tick(dt)
	if World.laps_on:
		World._lap("grounds")
	MapStacking.sync(players, dt)
	MapStacking.catches(players, tick)
	for p in players:  # (a friend carried along: a kindness)
		if p.carried != null and p.carrier == null and not p.out:
			Goals.carrying(p.slot, p.carried.slot, Vector2(p.velocity.x, p.velocity.z).length_squared() > 1.0, tick)
	Goals.say(hud)
	PetGrowth.say(hud, followers)
	if World.laps_on:
		World._lap("stacking")
	_player_contacts(dt)
	_pound_shoves()
	if World.laps_on:
		World._lap("player contacts")
	_map_entity_contacts(dt)
	if not _spans.is_empty() and _beam == Beam.NONE:
		_walk_bridges()
	if World.laps_on:
		World._lap("entity contacts")
	enemies.tick(dt)
	if faith != null:
		Session.day_tick(dt)  # (the day goes by: at night the levels are in the Dark)
		faith.tick(dt)
		faith.keep_out(enemies.foes)
	if World.laps_on:
		World._lap("enemies")
	weapons.tick(dt)
	if World.laps_on:
		World._lap("weapons")
	if carry != null:
		carry.tick(dt)
	if World.laps_on:
		World._lap("carry")
	things.tick(dt)
	if digs != null:
		digs.tick(dt)
	if World.laps_on:
		World._lap("things")
	if mounts != null:
		mounts.tick(dt)
	if World.laps_on:
		World._lap("mounts")
	_blocks_and_coins(dt)
	if game != null:
		if game.tick(dt):
			_game_over()
		_game_hud()
	_open_chests()
	_update_card()
	_place_card(dt)  # (slides clear of any little menu that opens under it)
	_update_camera(dt, false)
	if World.laps_on:
		World._lap("blocks, chests, card, camera")


var twins: MapTwins  # the Twin Berry's copies of players


## The players and their copies: everyone that fights, sets things off and picks things up.
func bodies() -> Array[MapPlayer]:
	if twins == null or twins.all.is_empty():
		return players
	var out: Array[MapPlayer] = []
	out.append_array(players)
	out.append_array(twins.all)
	return out


## The way `p` is steered by `f` (their camera's way round; bots steer by the map, not the camera).
func walk_dir(p: MapPlayer, f: InputFrame) -> Vector3:
	var dir := Vector3(f.move_x, 0.0, f.move_y)
	if not BotBrain.is_bot(int(_devices.get(p.slot, 0))):
		dir = DetMath.yaw(dir, f.yaw)
	return dir.normalized() if dir.length() > 1.0 else dir


## Gone into the sea or off the map (an open sea's for swimming: held in its bounds instead).
func out_of_bounds(p: MapPlayer) -> bool:
	if cave != null and cave.contains(p.global_position):
		return false
	var under := map.cell_of(p.global_position)
	if open_sea and not map.has_ground(under.x, under.y):
		_sea_bounds(p)
		return false
	return p.global_position.y < ((map.floor_height(under.x, under.y) + map.cell_relief(under.x, under.y)) * MapData.STEP - 1.0 if map.is_pool(under.x, under.y) else _sea_y - 1.15)


func _node_under(p: MapPlayer) -> Dictionary:
	var at := p.global_position
	for nc: Array in _node_centres():
		var center: Vector3 = nc[1]
		var reach := NODE_RADIUS * MapBuilder.node_scale(map, str((nc[0] as Dictionary).get("type", "")))  # (a bigger place, a longer reach)
		if absf(at.x - center.x) < reach and absf(at.z - center.z) < reach \
				and Vector2(at.x - center.x, at.z - center.z).length() < reach and at.y > center.y - 0.2:
			return nc[0]
	return {}


## [node, its centre on top] for each of the map's places, worked out once (they don't move while it's played;
## done again if the list changes). _node_under asked every player about every place every tick.
var _centres: Array = []
var _centres_of: Array = []


func _node_centres() -> Array:
	if not is_same(_centres_of, map.nodes) or _centres.size() != map.nodes.size():
		_centres_of = map.nodes
		_centres = []
		for n: Dictionary in map.nodes:
			_centres.append([n, map.cell_top(map.node_cell(n))])
	return _centres


func _activate(n: Dictionary, p: MapPlayer) -> void:
	if str(n.get("type", "")) in ["level", "minigame", "pipe"] and faith != null and faith.blocked(p):
		return  # (a heavy heart: repent and do something good first)
	if str(n.get("type", "")) in ["level", "minigame", "pipe"] and not may_start(p):
		Sfx.play(&"ui_back")
		hud.flash("Only P1 can start levels (Game rules: Anyone can start levels)", 1.6)
		return
	if not map.is_unlocked(n):
		Sfx.play(&"ui_back")
		_show_card_text("Locked - clear the level before it first!")
		return
	if in_section():
		match str(n.get("type", "")):
			"pipe":  # (every way out of a section - drawn as a portal - leads back into the level)
				leave_by_portal(n)
				return
			"level", "minigame":
				Sfx.play(&"ui_back")
				_show_card_text("Not from inside a 3D section: find the exit portal!")
				return
	match str(n.get("type", "")):
		"level":
			_start_door(n, p)  # (in through its door, then into the level)
		"house":
			var kind := str(n.get("kind", "items"))
			if kind == "shop":
				_own.open(MapMenus.Shop.new(self, p.slot))  # (theirs alone: the island carries on)
				return
			if kind == "petbox":
				if sanctuary != null:
					sanctuary.open_box(p.slot)
				return
			if _own.is_open(p.slot):
				return
			if not Session.use_house(map.path + "#" + str(n.id), p.slot):
				Sfx.play(&"ui_back")
				_show_card_text("Come back after clearing another level!")
				return
			var house := MapMenus.house_game(kind, self, p.slot)
			if house != null:  # (for whoever went in, in their part of the screen: everyone else plays on - OwnMenus)
				_own.open(house)
				return
			Session.next_powers[p.slot] = POWER_CYCLE[(p.slot + Session.progress().size()) % POWER_CYCLE.size()]
			Vfx.sound(&"powerup", p.global_position, p.color)
			_show_card_text("%s got a power-up for the next level!" % Session.tag_of(p.slot))
		"minigame":
			var path := MapData.minigame_path(str(n.get("game", "coin_rush")))
			if not Content.exists(path):
				_show_card_text("This minigame is coming soon!")
				return
			_enter_level(path, str(n.id))
		"pipe":
			var to := str(n.get("to", ""))
			if not Content.exists(to):
				_show_card_text("This pipe leads nowhere... yet!")
				return
			# (over a bridge: arriving at the other island's bridge, not its pipe)
			var bridge := str(n.get("kind", "")) == "bridge"
			Session.map_arrive = map.path + ("#bridge" if bridge else "")
			Session.map_path = to
			Session.map_return = {}
			if bridge:
				Sfx.play(&"dismount", p.global_position)
				_transition(MAP_SCENE)
			else:
				_start_dive(n, p)  # (a stump: in they jump, and down it they go)


func _enter_level(path: String, node_id: String) -> void:
	Sfx.play(&"ui_confirm")
	Session.play_path = path
	Session.level_realm = ("dark" if faith.party_dark() or Session.is_night() else "light") if faith != null and Session.experimental() else ""  # (its Dark or Light version: by sin, or by night)
	var idx := Session.LEVELS.find(path)
	if idx >= 0:
		Session.level_index = idx
	Session.from_map = true
	Session.map_return = {"map": map.path, "node": node_id}
	_transition("res://scenes/world.tscn")


## Into a level through its door (EntranceModels), as a little show - in the sim, as the stump's dive: every machine
## runs it on the same ticks and goes in on the same one. They walk up onto the doorstep; the door swings wide on the
## glow behind it (a 3D course's hatch: on its swirl); a wave back to the camera; then in they go, shrinking into the
## light, their pets hopping in after them; and the door swings shut behind them.
const DOOR_WALK := 0.42   # up to the door
const DOOR_OPEN := 0.8    # the door swings wide
const DOOR_WAVE := 1.2    # a wave back to the camera
const DOOR_IN := 1.72     # in through it, shrinking into the light
const DOOR_SHUT := 2.3    # the pets are in: the door swings shut
const DOOR_TIME := 2.45   # ...and into the level
const DOOR_STEP := 0.46   # the spot on the doorstep they stop at, in front of the door
const DOOR_DEEP := 0.4    # how far in they walk (out of sight)


## Everyone near whoever's going in comes along: they run over while the first one's at it, bunch up behind them, then
## hop in one after another (in the sim: the same on every machine). `_crowd` is {p, from, wait, way, at, run}: where
## they stood, where they wait, when they're in the air, how long their run is.
const CROWD_NEAR := 13.0  # this near to come along
const CROWD_HOP := 0.34   # a hop in
const CROWD_GAP := 0.16   # between two of them (closer with a big crowd)
const CROWD_ALL := 1.9    # ...so however many they are it takes no longer than this
var _crowd: Array[Dictionary] = []


## Who comes along with `p`, nearest first; they wait in rows behind `spot` (the first one's, on the way in, which goes
## `into`), and the first of them hops at `at`. How long it all takes on top.
## A stack comes as one (_bring_riders); `sinks`: down a stump, where a tall one takes a little longer to be all in.
func _gather(p: MapPlayer, spot: Vector3, into: Vector3, at: float, room: float, sinks := false) -> float:
	_crowd = []
	_riders_dive(p)
	var near: Array[MapPlayer] = []
	for q in players:
		if q != p and q.carrier == null and not q.out and not q.bubble and q.global_position.distance_to(spot) < CROWD_NEAR:
			near.append(q)
	near.sort_custom(func(a: MapPlayer, b: MapPlayer) -> bool:
		var da := a.global_position.distance_squared_to(spot)
		var db := b.global_position.distance_squared_to(spot)
		return da < db if da != db else a.slot < b.slot)
	var flat := Vector3(into.x, 0.0, into.z).normalized()
	var side := Vector3(-flat.z, 0.0, flat.x)
	var gap := minf(CROWD_GAP, CROWD_ALL / maxf(near.size(), 1))
	var extra := 0.0
	for i in near.size():
		var q := near[i]
		var row := i / 4
		var k := float(i % 4) - 1.5
		var wait := spot - flat * (room + row * 0.7 + absf(k) * 0.12) + side * (k * 0.75 + (0.3 if row % 2 == 1 else 0.0))
		wait.y = _stand_y(wait, spot.y)
		var from := q.global_position
		var far := Vector2(wait.x - from.x, wait.z - from.z).length()
		var hop_at := at + i * gap + extra
		var sink := Player.warp_extra(MapStacking.tower_above(q).size() + 1) if sinks else 0.0
		_crowd.append({"p": q, "from": from, "wait": wait, "at": hop_at, "run": clampf(far / 8.5, 0.15, maxf(hop_at - 0.1, 0.2)),
			"far": far, "wake": 0.05 * (q.slot % 5), "sink": sink})
		extra += sink
		q.diving = true
		q.dive_pets_t = -1.0
		_riders_dive(q)
	return 0.0 if near.is_empty() else (near.size() - 1) * gap + CROWD_HOP + extra


## Whoever's on `base`'s head goes in with them.
func _riders_dive(base: MapPlayer) -> void:
	for r in MapStacking.tower_above(base):
		r.diving = true
		r.dive_pets_t = -1.0
		r.dive_grip = []


## The stack on `base`'s head, wherever `base` is this tick: stood on each other, doing as it does, each one gone as they go
## under `rim` (a stump's), or with it (a doorway).
func _bring_riders(base: MapPlayer, rim := -INF) -> void:
	var under := base
	for r in MapStacking.tower_above(base):
		r.global_position = under.global_position + Vector3.UP * MapStacking.HEAD_OFFSET * under.dive_k.y
		r.face_dir = base.face_dir
		r.dive_pose = base.dive_pose
		r.dive_f = base.dive_f
		r.dive_k = base.dive_k
		r.dive_spin = base.dive_spin
		r.dive_face_cam = base.dive_face_cam
		r.dive_r = base.dive_r
		r.dive_centre = base.dive_centre
		r.dive_pets_t = base.dive_pets_t
		r.dive_gone = base.dive_gone if rim == -INF else r.global_position.y - MapPlayer.FEET + MapPlayer.DIVE_HEIGHT * r.dive_k.y < rim
		under = r


## The height of someone standing at `at`, by the ground there (`like`: what it is when there's no telling).
func _stand_y(at: Vector3, like: float) -> float:
	var y := map.cell_top(Vector2i(floori(at.x / MapData.CELL), floori(at.z / MapData.CELL))).y + MapPlayer.FEET
	return y if absf(y - like) < 1.6 else like


## The crowd at `t`: running over, waiting their turn on their toes, and in they hop, over to `goal` (going small: a
## doorway; or whole, and down: a stump, whose rim they go under at `under`).
func _tick_crowd(t: float, dt: float, goal: Vector3, small: bool, under := -INF) -> void:
	for c in _crowd:
		var q: MapPlayer = c.p
		if not is_instance_valid(q):
			continue
		var wait: Vector3 = c.wait
		var from: Vector3 = c.from
		var go := (t - float(c.wake)) / float(c.run)
		var u := (t - float(c.at)) / CROWD_HOP
		q.dive_grip = []
		q.dive_spin = 0.0
		q.dive_face_cam = false
		q.dive_k = Vector2.ONE
		if go < 1.0 and u < 0.0:  # (over they come)
			var f := clampf(go, 0.0, 1.0)
			var way := Vector3(wait.x - from.x, 0.0, wait.z - from.z)
			if way.length_squared() > 0.01:
				q.face_dir = way.normalized()
			q.global_position = from.lerp(wait, f) + Vector3.UP * 4.0 * f * (1.0 - f) * clampf(absf(wait.y - from.y) * 0.4, 0.0, 1.5)
			var steps := f * float(c.far) * 0.55
			q.dive_pose = "run" if f > 0.0 else "land"
			q.dive_f = steps - floorf(steps) if f > 0.0 else 0.999
			continue
		var ahead := Vector3(goal.x - wait.x, 0.0, goal.z - wait.z)
		if ahead.length_squared() > 0.01:
			q.face_dir = ahead.normalized()
		if u < 0.0:  # (there: bobbing, can't wait)
			var b := DetMath.sin(t * 11.0 + q.slot * 1.7)
			q.global_position = wait + Vector3.UP * 0.1 * maxf(b, 0.0)
			q.dive_pose = "land"
			q.dive_f = 0.999
			q.dive_k = Vector2(1.0 - 0.04 * b, 1.0 + 0.05 * b)
		elif u < 1.0:
			if _passed(t, dt, float(c.at)):
				Sfx.play(&"jump", wait, 1.0 + 0.05 * (q.slot % 5))
				Vfx.spawn("dust_land", wait - Vector3(0, MapPlayer.FEET, 0), q.color)
			var k := lerpf(1.0, 0.3, u * u) if small else 1.0
			q.global_position = wait.lerp(goal, u) + Vector3.UP * (0.9 if small else 1.9) * 4.0 * u * (1.0 - u)
			q.dive_pose = "jump"
			q.dive_f = u
			q.dive_k = Vector2(k, k) if small else Vector2(1.0 - 0.3 * u, 1.0 + 0.15 * u)
			q.dive_gone = (small and u > 0.9) or (u > 0.5 and q.global_position.y - MapPlayer.FEET + MapPlayer.DIVE_HEIGHT * q.dive_k.y < under)
		else:
			if _passed(t, dt, float(c.at) + CROWD_HOP):
				Sfx.play(&"pop", goal, 1.0 + 0.06 * (q.slot % 6))
				Vfx.spawn("sparkle", goal if small else Vector3(goal.x, under + 0.3, goal.z), q.color)
			q.dive_gone = true
			q.dive_pose = "run"
			q.dive_pets_t = t - float(c.at) - CROWD_HOP - float(c.sink)
			if float(c.sink) > 0.0:  # (a stack: on down, till the last of them is in)
				var down := MapStacking.HEAD_OFFSET * MapStacking.tower_above(q).size() + 0.5
				q.global_position = goal - Vector3.UP * down * clampf((u - 1.0) * CROWD_HOP / float(c.sink), 0.0, 1.0)
				q.dive_pose = "jump"
				q.dive_k = Vector2(0.7, 1.15)
	for c in _crowd:
		if is_instance_valid(c.p):
			_bring_riders(c.p, -INF if small else under)


func _start_door(n: Dictionary, p: MapPlayer) -> void:
	p = MapStacking.bottom_of(p)  # (up on someone: the one whose feet are on the ground walks in, with the lot of them)
	var path := str(n.get("level", ""))
	var vis: Dictionary = _node_vis.get(str(n.id), {})
	var ent: Variant = vis.get("door")
	if not (ent is Node3D) or not is_instance_valid(ent):  # (no doorway to show: straight in)
		_enter_level(path, str(n.id))
		return
	var e := ent as Node3D
	var ns := e.scale.x
	var mouth := e.to_global(EntranceModels.doorway())  # (the doorway's sill, its middle)
	var into := -e.global_basis.z.normalized()
	var feet := Vector3(0, MapPlayer.FEET, 0)
	_door = {"p": p, "t": 0.0, "from": p.global_position, "front": mouth - into * DOOR_STEP * ns + feet,
		"inside": mouth + into * DOOR_DEEP * ns + feet, "mouth": mouth, "into": into, "ent": e, "path": path,
		"id": str(n.id), "ns": ns}
	hud.hide_panel()
	for q in players:
		q.velocity = Vector3.ZERO
		q.input = InputFrame.empty()
	p.diving = true  # (its pets hop in after it: MapFollowers, into the doorway)
	p.dive_r = 0.2 * ns
	p.dive_centre = mouth + Vector3.UP * (0.42 * ns - (MapFollowers.STUMP_RIM - 0.15)) - into * 0.3 * ns
	_door.more = _gather(p, _door.front, into, DOOR_IN - 0.12, 0.95)
	for c in _crowd:
		(c.p as MapPlayer).dive_r = p.dive_r
		(c.p as MapPlayer).dive_centre = p.dive_centre


func _tick_door(dt: float) -> void:
	var t: float = float(_door.t) + dt
	_door.t = t
	var p: MapPlayer = _door.p
	var ent: Node3D = _door.ent
	_update_camera(dt, false)
	if not is_instance_valid(p) or not is_instance_valid(ent):
		var lv := str(_door.path)
		var id := str(_door.id)
		_door = {}
		_enter_level(lv, id)
		return
	var front: Vector3 = _door.front
	var inside: Vector3 = _door.inside
	var mouth: Vector3 = _door.mouth
	var into: Vector3 = _door.into
	var ns: float = _door.ns
	for q in players:
		q.velocity = Vector3.ZERO
		q.input = InputFrame.empty()
	var shut: float = DOOR_SHUT + maxf(float(_door.more) - 0.12, 0.0)  # (once the last of the crowd's in)
	_tick_crowd(t, dt, inside + Vector3.UP * 0.1, true)
	p.face_dir = into
	p.dive_grip = []
	p.dive_k = Vector2.ONE
	p.dive_spin = 0.0
	p.dive_face_cam = false
	if t < DOOR_WALK:  # (up onto the doorstep, in front of the door)
		var f := t / DOOR_WALK
		var from: Vector3 = _door.from
		p.global_position = from.lerp(front, f * f * (3.0 - 2.0 * f)) + Vector3.UP * 0.25 * DetMath.sin(PI * f) * float(from.y < front.y - 0.1)
		p.dive_pose = "run"
		p.dive_f = f * 1.5
	elif t < DOOR_OPEN:  # (the door swings wide - overshooting, settling - on the light behind it)
		var f := (t - DOOR_WALK) / (DOOR_OPEN - DOOR_WALK)
		p.global_position = front
		p.dive_pose = "land"
		p.dive_f = 0.999
		var s := DetMath.sin(PI * minf(f * 2.0, 1.0))
		p.dive_k = Vector2(1.0 - 0.06 * s, 1.0 + 0.08 * s)  # (up on their toes, looking in)
		var c := 1.70158
		var g := f - 1.0
		EntranceModels.swing(ent, 1.0 + c * g * g * g + (c - 1.0) * g * g)  # (an ease that overshoots: thrown open)
		if _passed(t, dt, DOOR_WALK):
			Sfx.play(&"gate", mouth)
		if _passed(t, dt, DOOR_WALK + 0.16):
			Vfx.spawn("sparkle", mouth + Vector3.UP * 0.5 * ns, p.color)
	elif t < DOOR_WAVE:  # (a wave back to the camera: here we go!)
		var f := (t - DOOR_OPEN) / (DOOR_WAVE - DOOR_OPEN)
		EntranceModels.swing(ent, 1.0)
		p.global_position = front
		p.dive_pose = "dance_cheer"
		p.dive_f = minf(f * 1.6, 0.999)
		p.dive_face_cam = true
		var pop := DetMath.sin(PI * minf(f * 3.0, 1.0))
		p.dive_k = Vector2(1.0 - 0.08 * pop, 1.0 + 0.12 * pop)
		if _passed(t, dt, DOOR_OPEN):
			Sfx.play(&"pop", p.global_position, 1.2)
	elif t < DOOR_IN:  # (in they go: walking into the light, shrinking away into it)
		var f := (t - DOOR_WAVE) / (DOOR_IN - DOOR_WAVE)
		var e := f * f
		EntranceModels.swing(ent, 1.0)
		p.global_position = front.lerp(inside, e)
		p.dive_pose = "run"
		p.dive_f = f * 1.8
		var k := lerpf(1.0, 0.3, e)
		p.dive_k = Vector2(k, k)
		p.dive_gone = f > 0.9
		if _passed(t, dt, DOOR_WAVE):
			Sfx.play(&"pipe", mouth)
	else:  # (in: the pets hop in after them, then the door swings shut with a puff)
		p.dive_gone = true
		p.dive_pose = "run"
		p.dive_pets_t = t - DOOR_IN
		var f := clampf((t - (shut - 0.22)) / 0.22, 0.0, 1.0)
		EntranceModels.swing(ent, 1.0 - f * f)
		if _passed(t, dt, DOOR_IN):
			Vfx.spawn("sparkle", mouth + Vector3.UP * 0.45 * ns, p.color)
		if _passed(t, dt, shut):
			Sfx.play(&"thud", mouth)
			Vfx.spawn("poof", mouth + Vector3.UP * 0.4 * ns - into * 0.15 * ns, p.color)
	_bring_riders(p)
	if t >= shut + DOOR_TIME - DOOR_SHUT:
		var lv := str(_door.path)
		var id := str(_door.id)
		_door = {}
		_enter_level(lv, id)


## An enemy got `p`, from `from`. Knocked back and dazed, and it costs the newest
## power-up. With none left, back to the nearest stop on the map (there are no
## lives to lose out here).
## Star power (as Player's star_t): STAR_TIME of being unbeatable from when it turns up in your power-ups (MapPlayer.
## star_t); after that it's spent out here, though one queued still starts the next level with its own. Simulation.
func _tick_star(p: MapPlayer, dt: float) -> void:
	if not p.powers.has("star"):
		p.star_t = 0.0
		p.star_seen = false
		return
	if not p.star_seen:
		p.give_star()
	p.star_t = maxf(p.star_t - dt, 0.0)


func hurt_player(p: MapPlayer, from: Vector3) -> void:
	if p.invuln > 0.0 or p.carrier != null or p.bubble or p.out or p.has_star():  # (star power: unbeatable)
		return
	if p.twin_of != null:  # (a copy pops at the first hit)
		twins.pop(p)
		return
	if game != null and game.on_hurt(p, from):
		return
	if faith != null:
		faith.harmed(p)  # (thrown here by a friend: their sin)
		if faith.on_hurt(p):
			return  # (the sanctuary, or the Breastplate of Righteousness)
	if PetGrowth.guarded(p):
		p.invuln = HURT_INVULN * PetGrowth.brave_mult(p.pet_brave)
		Sfx.play(&"pop", p.global_position)
		Vfx.spawn("sparkle_pop", p.global_position, p.color, {scale = 1.6})
		return
	p.invuln = HURT_INVULN * PetGrowth.brave_mult(p.pet_brave)
	SoulLight.hurt(p.slot)  # (darker round them a moment)
	if p.mount != "" and mounts != null:  # the mount takes the hit and runs off (as in a level)
		mounts.dismount(p, true, from)
		Vfx.sound(&"hurt", p.global_position, p.color, 1.2, p.facing)
		return
	var away := p.global_position - from
	away.y = 0.0
	p._bonk(away.normalized() if away.length_squared() > 0.001 else Vector3.BACK)
	Vfx.sound(&"hurt", p.global_position, p.color, 1.0, p.facing)
	var held: Array = Session.map_powers.get(p.slot, [])
	if _ankh_save(p):
		return
	if not held.is_empty():
		held.pop_back()
		return
	if faith != null and faith.helmet_save(p):
		return
	bubbles.knocked_out(p)  # (NSMBW: into a bubble a friend pops; in a level's 3D part, a life first)


## The Ankh (as Player._ankh_save), from a hit or a level's pit: spent, and you're back on safe ground, blinking a
## moment. False without one.
func _ankh_save(p: MapPlayer) -> bool:
	if not Session.map_powers_for(p.slot).has("ankh"):
		return false
	var held: Array = Session.map_powers.get(p.slot, [])
	if held.has("ankh"):
		held.erase("ankh")
	else:  # (picked up here: it's in the ones queued for the next level)
		var q: Array = Session.queued(p.slot).duplicate()
		q.erase("ankh")
		Session.next_powers[p.slot] = q
	p.global_position = map.safe_spot(p.last_safe, p.slot)
	p.velocity = Vector3.ZERO
	p.invuln = maxf(p.invuln, Tuning.ANKH_INVULN)
	Sfx.play(&"powerup", p.global_position, 1.3)
	Vfx.spawn("sparkle", p.global_position)
	return true


## Where someone comes back after everyone was bubbled (MapBubbles' wipe): in a level's 3D part the last
## checkpoint reached (else its Start); out on an island the nearest checkpoint or open stop to `near`.
func respawn_point(near: Vector3) -> Vector3:
	if in_section():
		if not checkpoints.is_empty():
			return checkpoints[-1]
		return map.cell_top(map.node_cell(map.node("start"))) if not map.node("start").is_empty() else near
	var best := near
	var best_d := INF
	var stops: Array[Vector3] = checkpoints.duplicate()
	for n in map.nodes:
		if map.is_unlocked(n):
			stops.append(MapBuilder.stand_spot(map, n))
	for at in stops:
		if at.distance_to(near) < best_d:
			best_d = at.distance_to(near)
			best = at
	return best


## Someone reached a goal flag on the map: once per visit, for everyone.
func reach_goal(p: MapPlayer) -> void:
	if game != null and game.mode == "race":  # (Race mode in a 3D level: the flag's the finish line)
		game.race_goal(p)
		return
	if p.carried != null or p.carrier != null:
		Achievements.add("stack_clears")
		if in_section():
			(section.get("world") as Node).set("stack_goal", true)
	if in_section():  # a section's goal flag is the level's: everyone's cleared it, and the results come up here
		Sfx.play(&"goal", p.global_position)
		_show_card_text("%s reached the goal!" % Session.tag_of(p.slot))
		level_over(p.slot)
		return
	Sfx.play(&"goal", p.global_position)
	Session.add_coins(p.slot, GOAL_COINS)
	Session.save_economy()
	_show_card_text("%s reached the goal!" % Session.tag_of(p.slot))


## A boss on the map is gone for good.
func boss_beaten(key: String, boss := "") -> void:
	Session.map_taken[key] = true
	Achievements.add("bosses")
	SoulLight.boss(players.map(func(q: MapPlayer) -> int: return q.slot))  # (everyone's circle bright)
	_show_card_text("Boss beaten!")
	var pet := Session.unlock_boss_pet(boss)  # (its own pet, for everyone playing)
	if pet >= 0:
		hud.flash("Everyone met %s! (a new pet)" % Followers.NAMES[pet], 3.0, Hud.pet_icon(pet), Hud.GOOD)


## (an open island's sea: the floor under the water, and the edge out past the island that turns you round)
func _sea_bounds(p: MapPlayer) -> void:
	var floor_y := _sea_y - SEA_DEPTH
	if p.global_position.y < floor_y:
		p.global_position.y = floor_y
		p.velocity.y = maxf(p.velocity.y, 0.0)
	var lo := -SEA_MARGIN * MapData.CELL
	var hi := Vector2((map.width + SEA_MARGIN) * MapData.CELL, (map.depth + SEA_MARGIN) * MapData.CELL)
	var at := p.global_position
	var back := Vector3(clampf(at.x, lo, hi.x), at.y, clampf(at.z, lo, hi.y))
	if back != at:
		p.global_position = back
		if (at.x < lo and p.velocity.x < 0.0) or (at.x > hi.x and p.velocity.x > 0.0):
			p.velocity.x = 0.0
		if (at.z < lo and p.velocity.z < 0.0) or (at.z > hi.y and p.velocity.z > 0.0):
			p.velocity.z = 0.0


## In the water: back to where they last stood, or the nearest land if that's out over
## the sea (a platform that moved on). Straight back in without ever landing (a bumper
## on the shore): that spot's no good, whatever the map says, so it's off to the Start.
func _splash(p: MapPlayer) -> void:
	Sfx.play(&"fall", p.global_position)
	if faith != null:
		faith.harmed(p)  # (thrown into the sea by a friend: their sin)
	if in_section():  # (a level's 3D part: the sea is a pit - into a bubble, a life first; the Ankh saves you)
		if not _ankh_save(p):
			bubbles.knocked_out(p)
		return
	if p.splashed:
		p.last_safe = map.cell_top(map.node_cell(map.node("start")))
	p.global_position = map.safe_spot(p.last_safe, p.slot)
	p.velocity = Vector3.ZERO
	p.splashed = true


## Landing on each other's heads, as in a level (Stacking._land_on_head): you ride on them - holding Jump, a
## ground pound, on a mount or in a party game (stomps) you bounce off instead. Coming down over a head pulls you
## in a little (HEAD_PULL), so a landing that's nearly on it sticks. Then: nudge apart when overlapping.
static var head_rides := true  # landing on a head rides it (tests that put players down on top of each other turn it off)
const HEAD_TOP := 0.75        # a head's top, up from the body's middle
const HEAD_LAND := 0.6        # how far out from a head's middle a landing counts
const HEAD_PULL_R := 1.4      # how far out a head starts pulling someone coming down onto it...
const HEAD_PULL_H := 2.5      # ...from up to this high above it
const HEAD_PULL := 6.0        # ...this fast (world units a second, at the middle; none at the edge)


func _player_contacts(dt := 1.0 / 60.0) -> void:
	for a in players:
		if a.carrier != null or a.velocity.y >= 0.0 or a.bounce_t > 0.0 or a.bubble or a.out:
			continue
		var feet := a.global_position.y - MapPlayer.FEET
		var was := feet - a.velocity.y * dt  # (where the feet were a step ago: a fast fall can't skip past a head)
		var can_ride := head_rides and game == null and a.pound == MapPlayer.Pound.NONE and a.mount == "" \
			and not a.input.is_held(InputFrame.JUMP) and not a.thrown and not a.stun_on_land and a.bonk_t <= 0.0 and a.pickup_cd <= 0.0
			# (not someone flung off a stack, thrown, or only just let go of: they land, or bounce, as they did)
		var pull: MapPlayer = null
		var pull_d := HEAD_PULL_R
		for b in players:
			if a == b or b.bubble or b.out or MapStacking.same_stack(a, b):
				continue
			var rides := can_ride and Session.may_stack(a.slot, b.slot)
			var flat := Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z)
			var head := b.global_position.y + HEAD_TOP
			if b.ground_up != Vector3.UP:  # (b on a steep face: over their head is out from it)
				var rel := b.unturned(a.global_position - b.global_position)
				flat = Vector2(rel.x, rel.z)
				head = HEAD_TOP - rel.y + a.global_position.y
			var d := flat.length()
			if rides and d < HEAD_LAND and was >= head - 0.05 and feet <= head + 0.3:
				MapStacking.attach(a, MapStacking.top_of(b), MapStacking.SNAP_TIME)
				a.landed_head = tick
				Sfx.play(&"ride", a.global_position)
				pull = null
				break
			if not rides and d < 0.5 and feet > head - 0.25 and feet < head + 0.3:  # (a bounce: as it always was)
				a.bounce(MapPlayer.JUMP * (1.22 if a.input.is_held(InputFrame.JUMP) else 1.0))
				if game != null:
					game.on_head_bounce(a, b)
				pull = null
				break
			if rides and d < pull_d and feet >= head - 0.05 and feet - head < HEAD_PULL_H:
				pull = b  # (the nearest head under them)
				pull_d = d
		if pull != null and pull_d > 0.001:
			var to := pull.unturned(pull.global_position - a.global_position)
			to = pull.turned(Vector3(to.x, 0.0, to.z))
			var step := minf(HEAD_PULL * (1.0 - pull_d / HEAD_PULL_R) * dt, pull_d)
			a.global_position += to / pull_d * step
	for i in players.size():
		for j in range(i + 1, players.size()):
			var a := players[i]
			var b := players[j]
			if a.carrier != null or b.carrier != null or a.bubble or b.bubble or a.out or b.out:
				continue
			var d := Vector3(b.global_position.x - a.global_position.x, 0, b.global_position.z - a.global_position.z)
			if a.ground_up != Vector3.UP:  # (on a steep face: apart along it)
				var rel := a.unturned(b.global_position - a.global_position)
				var gap := Vector2(rel.x, rel.z).length()
				if gap < 0.55 and gap > 0.001 and absf(rel.y) < 0.8 and not MapStacking.same_stack(a, b):
					var off := a.turned(Vector3(rel.x, 0.0, rel.z) / gap * (0.55 - gap) * 0.5)
					a.global_position -= off
					b.global_position += off
				continue
			if absf(d.x) >= 0.55 or absf(d.z) >= 0.55:
				continue  # (nowhere near: most pairs, most of the time)
			var l := d.length()
			if l < 0.55 and absf(a.global_position.y - b.global_position.y) < 0.8 and not MapStacking.same_stack(a, b):
				var push := (d / maxf(l, 0.001)) if l > 0.001 else Vector3(1, 0, 0)
				push *= (0.55 - l) * 0.5
				if lockstep != null:  # online: straight apart. A push stopped part-way by a wall can stop one
					a.global_position -= push  # bit apart in the browser build and the download, and that grows;
					b.global_position += push  # the next step's slide takes them out of any wall instead
				elif a.box_world != null and b.box_world != null:
					a.box_world.call(&"slide", a, -push)  # (offline: apart, stopped by walls)
					b.box_world.call(&"slide", b, push)
				else:
					a.move_and_collide(-push)
					b.move_and_collide(push)


## PvP on: a ground pound landing on someone or right beside them shoves them away and stuns them (as the 2D
## levels': Pvp.pound_beside). It costs them nothing. Battle has its own hits (MapGame._battle_hits).
func _pound_shoves() -> void:
	if not bool(Session.rule("pvp")) or (game != null and game.mode == "battle"):
		return
	for a in players:
		if a.pound_land_t != Tuning.POUND_JUMP_WINDOW or a.out or a.bubble:  # (landed one this tick)
			continue
		for b in players:
			if b == a or b.out or b.bubble or b.carrier != null or b.invuln > 0.0 or b.has_star() or not b.grounded() \
					or b.pound_land_t > 0.0 or MapStacking.same_stack(a, b) or _pound_allies(a, b):
				continue  # (someone landing their own pound with you is in it together)
			var d := a.unturned(b.global_position - a.global_position)
			var flat := Vector2(d.x, d.z).length()
			if flat > MapEnemies.POUND_SHOCK or absf(d.y) > 1.0:
				continue
			var away := Vector3(d.x, 0.0, d.z) / flat if flat > 0.01 else Vector3(a.face_dir.x, 0.0, a.face_dir.z).normalized()
			if away == Vector3.ZERO:
				away = Vector3.BACK
			var up := b.velocity.y
			if b.mount == "":
				b._bonk(away)
				up = b.velocity.y
			else:  # (in the saddle: shoved, not sat down)
				up = -Tuning.BONK_KNOCK.y * MapPlayer.MAP_SCALE
			var knock := away * Tuning.PVP_KNOCK_X * MapPlayer.MAP_SCALE
			b.velocity = (Vector3(knock.x, up, knock.z) * MapCarry.SNAP).round() / MapCarry.SNAP
			b.invuln = Tuning.PVP_INVULN
			Vfx.sound(&"hurt", b.global_position, b.color, 1.1, b.facing)


func _pound_allies(a: MapPlayer, b: MapPlayer) -> bool:
	if game != null and game.mg != null and game.mg.team_game():
		return Minigame.team_of(a.slot) == Minigame.team_of(b.slot)
	return Session.teams_on() and Session.team_of(a.slot) != 0 and Session.team_of(a.slot) == Session.team_of(b.slot)


func _map_entity_contacts(dt: float) -> void:
	for interactive in _interactives:
		interactive.cooldown = maxf(float(interactive.cooldown) - dt, 0.0)
		var type := str(interactive.type)
		var at: Vector3 = interactive.position
		var entity: Dictionary = interactive.entity
		if type == "geyser":
			interactive.timer = maxf(float(interactive.timer) - dt, 0.0)
			interactive.active = maxf(float(interactive.active) - dt, 0.0)
			if interactive.timer <= 0.0 and interactive.active <= 0.0:
				interactive.timer = maxf(float(entity.get("period", 3.0)), 0.1)
				interactive.active = MAP_GEYSER_ACTIVE_TIME
		if type in ["spring", "bumper"] and interactive.cooldown > 0.0:
			continue
		for p in bodies():
			if p.carrier != null:
				continue
			var offset := p.global_position - at
			var flat := Vector2(offset.x, offset.z)
			if type == "spring":
				var feet := p.global_position.y - MapPlayer.FEET
				if flat.length() >= 0.72 or absf(feet - at.y) > 0.65 or p.velocity.y > 0.2:
					continue
				Achievements.add("bounces")
				p.bounce(MAP_SPRING_BOUNCE)
				Sfx.play(&"spring", at)
				interactive.cooldown = MAP_INTERACTIVE_COOLDOWN
				break
			if type == "bumper":
				if flat.length() >= 0.9 or absf(offset.y) >= 1.2:
					continue
				var away := Vector3(flat.x, 0.0, flat.y)
				away = away.normalized() if away.length_squared() > 0.001 else Vector3.RIGHT
				p.velocity.x = away.x * MAP_BUMPER_LAUNCH
				p.velocity.z = away.z * MAP_BUMPER_LAUNCH
				p.bounce(MAP_BUMPER_BOUNCE)
				Sfx.play(&"bounce", at)
				interactive.cooldown = MAP_INTERACTIVE_COOLDOWN
				break
			if type == "fan":
				var left := at.x - MapData.CELL * 0.5
				var width := maxf(float(entity.get("w", 2)), 1.0) * MapData.CELL
				var height := maxf(float(entity.get("h", 6)), 1.0) * MapData.STEP
				var feet := p.global_position.y - MapPlayer.FEET
				if p.global_position.x < left or p.global_position.x > left + width \
					or absf(offset.z) > MapData.CELL * 0.45 or feet < at.y or feet > at.y + height:
					continue
				p.velocity.y += MAP_FAN_ACCEL * dt
			if type == "geyser" and interactive.active > 0.0:
				var height := maxf(float(entity.get("h", 8)), 1.0) * MapData.STEP
				var feet := p.global_position.y - MapPlayer.FEET
				if flat.length() >= 0.8 or feet < at.y or feet > at.y + height:
					continue
				p.velocity.y += MAP_GEYSER_ACCEL * dt


## A ? block's power-up pops out of its top, as in a level, and hops down beside it to be picked up (by
## whoever gets there: it goes to the one who touches it). Simulation: every machine moves it alike.
const POP_RISE := 0.35
const POP_HOP := 0.45


func _pop_power(kind: String, at: Vector3, by: MapPlayer, n: int) -> void:
	var sp := Sprite3D.new()
	sp.texture = PowerLooks.icon(kind)
	# about a box wide, whatever the icon's size (the 3D style's icons are far bigger than the pixel ones)
	var px := maxf(float(maxi(sp.texture.get_width(), sp.texture.get_height())), 1.0) if sp.texture != null else 32.0
	sp.pixel_size = POP_POWER_SIZE / px
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.position = at
	add_child(sp)
	var away := Vector3(at.x - by.global_position.x, 0.0, at.z - by.global_position.z)
	if away.length() < 0.05:  # (straight under it: off to one side, the same side on every machine)
		away = DetMath.yaw(Vector3.RIGHT, float(n % 4) * PI * 0.5)
	var land := at + away.normalized() * 1.3
	var cell := map.cell_of(land)
	if map.has_land(cell.x, cell.y):
		land.y = map.cell_top(cell).y + 0.6
	else:
		land = at + Vector3.UP * 0.75  # (water or a cliff edge there: it sits on top of the block)
	_coins.append({"node": sp, "key": "", "kind": "powerup", "power": kind,
		"pop": {"t": 0.0, "from": at, "top": at + Vector3.UP * 0.75, "land": land}})


## The coins turning (presentation): once a frame, after a tick that reached _blocks_and_coins (so they hold still
## while the island waits - a menu, the pause - as when they turned in the tick), not once a tick.
const COIN_FAR := 40.0
var _coin_spin_due := false
var _coin_turn := 0


func _spin_coins() -> void:
	if not _coin_spin_due:
		return
	_coin_spin_due = false
	_coin_turn += 1
	# (one far off turns every 4th time, they take turns at it: it's a few pixels wide. In splitscreen all of them do)
	var eye := camera.global_position if camera != null and camera.is_inside_tree() and (split == null or not split.active) else Vector3.INF
	for i in _coins.size():
		var c := _coins[i]
		if (i + _coin_turn) % 4 != 0 and eye != Vector3.INF and is_instance_valid(c.node) \
				and eye.distance_squared_to((c.node as Node3D).position) > COIN_FAR * COIN_FAR:
			continue
		if c.has("pop") or str(c.get("kind", "")) == "green_crown":
			continue  # (on its way out of a block; the green crown turns itself)
		var sp: Sprite3D = c.node
		if not is_instance_valid(sp):
			continue
		if sp.layers == 0:  # a 3D coin turns for real
			var c3: Node3D = sp.get_node_or_null(^"Coin3D")
			if c3 != null:
				sp.scale.x = 1.0
				c3.rotation.y = _t * 2.6 + i
				continue
		sp.scale.x = absf(DetMath.cos(_t * 3.0 + i)) * 0.8 + 0.2


func _blocks_and_coins(dt: float) -> void:
	for blk in _blocks:
		var node: MeshInstance3D = blk.node
		blk.bump = maxf(blk.bump - dt, 0.0)
		node.position.y = blk.base_y + DetMath.sin(blk.bump / 0.2 * PI) * 0.25
		node.rotation.y = 0.0 if blk.used else DetMath.sin(_t * 1.5) * 0.2
		if blk.used:
			continue
		for p in bodies():
			var flat := Vector2(p.global_position.x - node.position.x, p.global_position.z - node.position.z)
			if flat.length() >= 0.7:
				continue
			# the box is solid now: hit from below the head stops at its underside (rising, or
			# just stopped by it), or a ground pound lands on its top
			var head := p.global_position.y + 0.85
			var feet := p.global_position.y - MapPlayer.FEET
			var bumped: bool = head > blk.base_y - 0.62 and head < blk.base_y and (p.velocity.y > 0.0 or p.ceiled())
			var pounded: bool = p.pound_impact_t > 0.0 and absf(feet - (blk.base_y + 0.475)) < 0.2
			if bumped or pounded:
				if bumped:
					p.velocity.y = -2.0
				blk.used = true
				blk.bump = 0.2
				Rainbow.set_box(blk.mat, blk.tex, true)
				Session.map_taken[blk.key] = true
				var kind := str(blk.get("power", ""))  # (one the map's maker filled: always that)
				if kind == "":
					kind = POWER_CYCLE[(p.slot + _blocks.find(blk)) % 3]
				_pop_power(kind, node.position, p, _blocks.find(blk))  # (out it comes: go and grab it)
				Sfx.play(&"item_appear", node.position)
				break
	if _perks_due:  # (the first tick, someone joined, or changed their pets)
		_perks_due = false
		for p in players:
			PetGrowth.give_perk(p, p.slot, game != null)
	var magnets: Array[MapPlayer] = []  # (who has the Coin Magnet, or a flying buddy: asked once a tick, not once a coin)
	for p in bodies():
		if p.has_power("magnet") or p.pet_pull > 0:
			magnets.append(p)
	_coin_spin_due = true  # (the coins turn once a frame, in _process: presentation)
	# Who could reach a coin in each 2x2 cell (0.85 either way of them): a coin asks only its own cell's players,
	# in the same order as before, instead of every player - hundreds of coins on an island.
	var reach_cells := {}
	for p in bodies():
		var pp := p.global_position
		for cz in range(floori((pp.z - 0.85) / 2.0), floori((pp.z + 0.85) / 2.0) + 1):
			for cx in range(floori((pp.x - 0.85) / 2.0), floori((pp.x + 0.85) / 2.0) + 1):
				var key := Vector2i(cx, cz)
				if not reach_cells.has(key):
					reach_cells[key] = []
				(reach_cells[key] as Array).append(p)
	var pull_cells := {}  # (and the cells a Coin Magnet or a flying buddy could draw a coin from)
	for p in magnets:
		var pp := p.global_position
		var r := (Tuning.MAGNET_REACH if p.has_power("magnet") else PetGrowth.pull_reach(p.pet_pull)) * MapPlayer.MAP_SCALE
		for cz in range(floori((pp.z - r) / 2.0), floori((pp.z + r) / 2.0) + 1):
			for cx in range(floori((pp.x - r) / 2.0), floori((pp.x + r) / 2.0) + 1):
				pull_cells[Vector2i(cx, cz)] = true
	for i in range(_coins.size() - 1, -1, -1):
		var c := _coins[i]
		var cell: Variant = c.get("cell")  # (a coin at rest keeps its cell: with nobody near it there's nothing more to ask)
		if cell != null and not reach_cells.has(cell) and not pull_cells.has(cell):
			continue
		var sp: Sprite3D = c.node
		var kind := str(c.get("kind", ""))
		var kind_c := kind if c.has("kind") else "coin"
		if c.has("pop"):  # a power-up on its way out of a ? block: up out of it, then a hop down beside it
			var pop: Dictionary = c.pop
			pop.t = float(pop.t) + dt
			var top: Vector3 = pop.top
			var land: Vector3 = pop.land
			if float(pop.t) < POP_RISE:
				sp.position = (pop.from as Vector3).lerp(top, maxf(float(pop.t), 0.0) / POP_RISE)
				continue
			var k := minf((float(pop.t) - POP_RISE) / POP_HOP, 1.0)
			sp.position = top.lerp(land, k) + Vector3.UP * DetMath.sin(k * PI) * 0.8
			if k >= 1.0:
				c.erase("pop")
		if kind_c == "coin" and not magnets.is_empty():  # the Coin Magnet (as pickups.gd): coins this close fly to you
			var to_p: MapPlayer = null
			var best := INF
			for p in magnets:
				var off := p.global_position.distance_to(sp.position)
				if off < best and off < (Tuning.MAGNET_REACH if p.has_power("magnet") else PetGrowth.pull_reach(p.pet_pull)) * MapPlayer.MAP_SCALE:
					to_p = p
					best = off
			if to_p != null:
				sp.position = sp.position.move_toward(to_p.global_position,
					(Tuning.MAGNET_SPEED if to_p.has_power("magnet") else PetGrowth.PULL_SPEED) * MapPlayer.MAP_SCALE * dt)
				c.erase("cell")
		if kind == "blue" and not bool(c.get("on", false)):
			continue  # (an outline: nobody can take it until its switch)
		var at := sp.position
		var in_cell := Vector2i(floori(at.x / 2.0), floori(at.z / 2.0))
		if not c.has("pop"):
			c.cell = in_cell
		var reach: Variant = reach_cells.get(in_cell)
		if reach == null:
			continue  # (nobody near enough)
		for p: MapPlayer in reach:
			var pp := p.global_position
			if absf(pp.x - at.x) >= 0.85 or absf(pp.z - at.z) >= 0.85 or absf(pp.y - at.y) >= 0.85:
				continue  # (too far on one axis: too far, without the square root)
			if pp.distance_to(at) < 0.85:
				p = p.who()  # (a copy's find is its player's)
				var gets = BotBrain.finder(p, self, kind in ["green", "green_crown"] and BotBrain.leaves_on(p, self) or kind_c == "powerup" and BotBrain.leaves_power_on(p, self))
				if gets == null:
					continue  # (a bot: that's for the people)
				p = BotBrain.fetched(gets, self) if kind_c == "coin" else gets
				if kind in ["green", "green_crown", "blue"]:
					sp.queue_free()
					_coins.remove_at(i)
					_take_special_coin(c, p)
					hud.refresh_roster_card(p.slot, p.powers)
					break
				if str(c.key) != "":
					Session.map_taken[c.key] = true
				if kind_c == "powerup":
					var pkind := str(c.get("power", "speed"))
					if pkind in Pickups.POWER_KINDS:
						Session.queue_power(p.slot, pkind)
						p.set_powers(Session.map_powers_for(p.slot))
						if pkind == "star":
							p.give_star()  # (another star: its time starts over)
						_show_card_text("%s got %s!" % [Session.tag_of(p.slot), World.POWER_NAMES.get(pkind, pkind)])
					else:
						push_warning("World map: unknown power-up kind '%s'" % pkind)
						Session.map_taken.erase(c.key)
						continue
					Sfx.play(&"powerup", sp.position)
					Achievements.add("powerups")
				elif game != null and game.on_coin(p, sp.position):
					Sfx.play(&"coin", sp.position)  # (Coin Rush: a point; paid out at the end)
				else:
					var look := str(c.get("look", "coin"))
					var got := CoinKinds.value(look)  # (a red coin: five)
					var extra := PetGrowth.extra_coins(p, got)
					var each := PetGrowth.shared(p, got)  # (as World.add_coins: Share the Love)
					if each > 0 and players.size() < 2:
						extra += each
					elif each > 0:
						for q in players:
							if q != p:
								Session.add_coins(q.slot, each)
								Vfx.spawn("sparkle_pop", q.global_position + Vector3(0, 0.6, 0), q.color, {scale = 0.8})
								hud.refresh_roster_card(q.slot, q.powers)
					Session.add_coins(p.slot, got + extra)
					Achievements.add("coins", got + extra)
					if extra > 0:
						Vfx.spawn("sparkle_pop", sp.position + Vector3(0, 0.5, 0), -1, {scale = 0.9})
					Session.save_economy_soon()
					Sfx.play(&"coin", sp.position, CoinKinds.pitch(look))
					if look == CoinKinds.RED:
						Vfx.spawn("sparkle", sp.position, -1, {scale = 1.1})
				sp.queue_free()
				_coins.remove_at(i)
				hud.refresh_roster_card(p.slot, p.powers)
				break


# ============================================================================
# Camera
# ============================================================================

## A brand-new save's first visit to World 1: letterbox bars, the world's name on a
## banner and a fanfare while the camera swoops down from high over the whole map
## to the players (everyone held still; Jump skips it). Seen once per save
## (Session.seen_maps["opening"]).
func _start_opening() -> void:
	if not _pop_pending.is_empty():  # (everyone waits hidden in the stump: always shot out, so nobody stays hidden)
		_start_pop()
		return
	if _cine_pending and not Session.map_test and not in_section() and game == null:
		_start_arrival()
		return
	if _start_unlock():
		return
	if Session.map_test or Session.skip_intros or not ArrivalMovie.first_look():
		return
	Session.seen_maps["opening"] = true
	Session.save_progress()
	_opening_t = OPENING_TIME
	hud.boss_intro(Session.world_name(0), "World 1", OPENING_TIME - 0.3)
	Sfx.play(&"secret")
	_update_camera(0.0, true)


## An island's arrival (fast travel, the campaign's start: Session.map_arrive's "#cine", the same on every machine):
## letterbox bars, the world and its town on a banner, the camera high over the sea circling the whole island, then
## gliding in over the land and settling behind everyone on the spawn platform (held still; Jump skips it).
var _cine_pending := false
var _opening_wait := false  # offline: the opening starts once the loading screen is gone (Loading.busy)
var _arrival := false     # the opening that's playing is an island's arrival (its own camera path)


func _start_arrival() -> void:
	_cine_pending = false
	_arrival = true
	Session.seen_maps["opening"] = true
	_opening_t = OPENING_TIME
	var banner := _arrival_banner()
	hud.boss_intro(banner[0], banner[1], OPENING_TIME - 0.3)
	Sfx.play(&"secret")
	_update_camera(0.0, true)


## The banner of the opening about to play here (Loading starts a phone's film of it as the loading screen lifts:
## ArrivalMovie); [] when there's none.
func opening_banner() -> Array:
	if in_section() or game != null or Session.map_test or Session.skip_intros or not _pop_pending.is_empty() or not _unlock.is_empty():
		return []
	if _cine_pending or _arrival:
		return _arrival_banner()
	if _opening_t > 0.0 or (_fresh.is_empty() and ArrivalMovie.first_look()):
		return [Session.world_name(0), "World 1"]
	return []


func _arrival_banner() -> Array:
	var w := Session.world_number_of_map(str(map.path))
	var areas: Variant = map.extra.get("areas")
	var town := str((areas as Array)[0][0]) if areas is Array and not (areas as Array).is_empty() else ""
	return [map.name if town == "" else "%s  -  %s" % [map.name, town], "World %d" % w if w > 0 else ("Home of every pet you've met" if sanctuary != null else "")]


## A phone's own opening shot (under the film, or without one): from a little way off, gliding in behind everyone.
## The view over the whole island is more than a phone draws smoothly.
static var phone_opening := -1


static func _short_opening() -> bool:
	return Session.phone_web() if phone_opening < 0 else phone_opening == 1


## The fast travel the full map asks for (MapScreen, through Net's travel event online so it starts on the same tick
## everywhere): everyone beams off to that island, if it's open and it's not this one.
func map_travel(to: String) -> void:
	if to == str(map.path) or not MapScreen.LAYOUT.has(to) or _beam != Beam.NONE or _leaving or in_section() or not _unlock.is_empty():
		return
	var w := Session.world_number_of_map(to) - 1
	if to != MapScreen.SANCTUARY and (w < 0 or not open_worlds().has(w)):
		return
	_beam_world = to
	ArrivalMovie.fetch(to)
	Achievements.add("travels")
	hud.flash("Off to %s!" % (str(Session.WORLDS[w].name) if w >= 0 else "the " + PetSanctuary.NAME), 1.4, null, Color.GOLD)
	_beam = Beam.UP
	_beam_t = 0.0
	for p in players:
		p.beam_k = 0.0
		MapBeam.spawn(self, p.global_position - Vector3(0, MapPlayer.FEET, 0), true,
			Session.look_color(Session.color_index_of(p.slot)))
		Vfx.spawn("warp", p.global_position, p.color)
	_tick_beam(0.0)
	Sfx.play(&"dismount", players[0].global_position if not players.is_empty() else Vector3.ZERO)


## The full map's travel button, on this machine: online it goes to the host as an event (applied on one tick by every
## machine), on its own it goes now.
func ask_travel(to: String) -> void:
	if lockstep != null:
		Net.roster_event({"op": "travel", "map": to})
	else:
		map_travel(to)


# --- A level cleared for the first time: what it opened, shown ------------------------------------------------

const UNLOCK_IN := 0.7      # the camera leaves the players
const UNLOCK_GO := 1.9      # ...follows the colour along the path to the new place
const UNLOCK_AT := 1.7      # ...and holds on it: the lock bursts and its colours rise
const UNLOCK_OUT := 1.1     # ...then back
const UNLOCK_HOLD := 90     # a tap never skips it, nor a bot: someone has to press Jump and keep it held this many ticks
const UNLOCK_SHOWN := 2     # this many are visited in turn; any others open along with the last

var _fresh := {}            # node id -> its turn (0 on): opened by the level just cleared (the same on every machine)
var _trails: Node3D
var _places := {}           # node id -> {parts, label} (MapBuilder)
var _unlock := {}           # the scene playing: {ids, ways, turns, len, looks} (its clock is _opening_t, in the sim)
var _unlock_cam := []       # [where it looks, how far off, its yaw, its pitch], eased


## What the level just cleared for the first time opened here (Session.map_return's "first": World's results).
func _find_fresh() -> void:
	_fresh = {}
	var back := Session.map_return
	if in_section() or game != null or not bool(back.get("first", false)) or str(back.get("map", "")) != str(map.path):
		return
	back.erase("first")  # (once)
	if Session.skip_intros:
		return
	var turn := 0
	var opened := map.opened_by(str(back.get("node", "")))
	opened.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:  # (levels first; then as the island lists them)
		var la := int(str(a.get("type", "")) != "level")
		var lb := int(str(b.get("type", "")) != "level")
		return la < lb if la != lb else map.nodes.find(a) < map.nodes.find(b))
	for n in opened:
		_fresh[str(n.id)] = mini(turn, UNLOCK_SHOWN - 1)
		if str(n.get("type", "")) == "level" or turn == 0:
			turn += 1


func _start_unlock() -> bool:
	if _fresh.is_empty():
		return false
	var turns := 0
	for id: String in _fresh:
		turns = maxi(turns, int(_fresh[id]) + 1)
	_unlock = {"turns": turns, "len": UNLOCK_IN + (UNLOCK_GO + UNLOCK_AT) * turns + UNLOCK_OUT, "ways": [], "looks": {}, "burst": {}, "held": {}}
	_opening_t = _unlock.len
	for i in turns:
		var id: String = _fresh.keys().filter(func(k: String) -> bool: return int(_fresh[k]) == i)[0]
		var way := MapTrails.way_to(map, id)
		var to := map.cell_top(map.node_cell(map.node(id)))
		way.append(to)
		_unlock.ways.append([id, way])
	for id: String in _fresh:
		_grey_again(id)
	var first := map.node(str(_unlock.ways[0][0]))
	hud.boss_intro(_unlock_name(first), "Unlocked!", float(_unlock.len) - 0.4)
	Sfx.play(&"ui_move")
	_unlock_cam = []
	_update_camera(0.0, true)
	return true


func _unlock_name(n: Dictionary) -> String:
	match str(n.get("type", "")):
		"level":
			return "%s  %s" % [str(n.get("id", "")), preload("res://scripts/entities/hub_door.gd").level_title(str(n.get("level", "")))]
		"pipe":
			return _pipe_label(n)
	return PlaceModels.name_of(n)


## A place just opened, put back as it was while it was locked, for the scene to open it.
func _grey_again(id: String) -> void:
	var pl: Dictionary = _places.get(id, {})
	if pl.is_empty():
		return
	var n := map.node(id)
	var look := {"words": "", "lock": null, "boards": null}
	for part: Node3D in pl.parts:
		LockedLook.cover(part)
	if pl.label != null:
		look.words = (pl.label as Label3D).text
		look.colour = (pl.label as Label3D).modulate
		(pl.label as Label3D).text = "?"
		(pl.label as Label3D).modulate = Color(0.66, 0.67, 0.74)
	var vis: Dictionary = _node_vis.get(id, {})
	if vis.get("door") != null:
		var door: Node3D = vis.door
		var boss := bool(n.get("boss", false))
		var shut := EntranceModels.instance(map.theme, not MapBuilder.has_tiles(str(n.get("level", ""))), boss, EntranceModels.LOCKED)
		shut.transform = door.transform
		look.lock = MapBuilder.hang_padlock(shut, boss)
		LockedLook.cover(shut)
		door.get_parent().add_child(shut)
		door.visible = false
		look.boards = shut
		for sp: Sprite3D in vis.medals:
			sp.visible = false
	_unlock.looks[id] = look


## The lock bursts: the boarded door is gone, the real one there (grey still: its colour rises next).
func _unlock_burst(id: String) -> void:
	_unlock.burst[id] = true
	var look: Dictionary = _unlock.looks.get(id, {})
	var at := map.cell_top(map.node_cell(map.node(id))) + Vector3(0, 1.1, 0.8)
	if look.get("boards") != null:
		var shut: Node3D = look.boards
		at = (look.lock as Node3D).global_position
		shut.queue_free()
		look.boards = null
		(_node_vis[id].door as Node3D).visible = true
	Vfx.spawn("poof", at, -1, {scale = 1.4})
	Vfx.spawn("sparkle", at, -1, {scale = 1.8})
	Sfx.play(&"gate", at)
	Sfx.play(&"secret", at)


## Everything the scene shows at second `t` of it. Presentation only.
func _unlock_show(t: float) -> void:
	var turns := int(_unlock.turns)
	var each := UNLOCK_GO + UNLOCK_AT
	var at := clampf(t - UNLOCK_IN, 0.0, each * turns)
	var turn := mini(int(at / each), turns - 1)
	var go := clampf((at - turn * each) / UNLOCK_GO, 0.0, 1.0)
	MapTrails.show_to(_trails, (turn + smoothstep(0.0, 1.0, go)) / turns if t < UNLOCK_IN + each * turns - UNLOCK_AT * 0.5 else 1.0)
	for id: String in _fresh:
		var k := clampf((at - int(_fresh[id]) * each - UNLOCK_GO - 0.15) / (UNLOCK_AT * 0.62), 0.0, 1.0)
		if k <= 0.0:
			continue
		if not _unlock.burst.has(id):
			_unlock_burst(id)
		var pl: Dictionary = _places.get(id, {})
		var low := map.cell_top(map.node_cell(map.node(id))).y - 0.3
		for part: Node3D in pl.get("parts", []):
			LockedLook.rise(part, low + k * 5.5, k)
		var look: Dictionary = _unlock.looks.get(id, {})
		if k >= 0.6 and str(look.get("words", "")) != "":
			(pl.label as Label3D).text = look.words
			(pl.label as Label3D).modulate = look.colour
			look.words = ""
			for sp: Sprite3D in _node_vis.get(id, {}).get("medals", []):
				sp.visible = true


## All of it open and in colour (over, or skipped).
func _unlock_done() -> void:
	for id: String in _fresh:
		if not _unlock.burst.has(id):
			_unlock_burst(id)
		var pl: Dictionary = _places.get(id, {})
		for part: Node3D in pl.get("parts", []):
			LockedLook.uncover(part)
		var look: Dictionary = _unlock.looks.get(id, {})
		if str(look.get("words", "")) != "":
			(pl.label as Label3D).text = look.words
			(pl.label as Label3D).modulate = look.colour
		for sp: Sprite3D in _node_vis.get(id, {}).get("medals", []):
			sp.visible = true
	MapTrails.show_to(_trails, 1.0)
	_unlock = {}
	_fresh = {}


## Where the scene's camera looks from at second `t`: [at, how far, yaw, pitch], easing after it.
func _unlock_view(t: float, dt: float) -> Array:
	var goal := [_cam_target, _cam_dist, cam_yaw, maxf(cam_pitch, PITCH_MIN)]
	var each := UNLOCK_GO + UNLOCK_AT
	var turns := int(_unlock.turns)
	if t < UNLOCK_IN + each * turns:
		var at := maxf(t - UNLOCK_IN, 0.0)
		var turn := mini(int(at / each), turns - 1)
		var go := smoothstep(0.0, 1.0, clampf((at - turn * each) / UNLOCK_GO, 0.0, 1.0))
		var way: PackedVector3Array = _unlock.ways[turn][1]
		var f := go * (way.size() - 1)
		var i := mini(int(f), way.size() - 1)
		var spot := way[i].lerp(way[mini(i + 1, way.size() - 1)], f - i)
		var near := smoothstep(0.7, 1.0, go)
		goal = [spot + Vector3(0, 1.3 * near, 0), lerpf(15.0, 9.5, near), 0.0, deg_to_rad(lerpf(38.0, 22.0, near))]
	if _unlock_cam.is_empty():
		_unlock_cam = [_cam_target, _cam_dist, cam_yaw, maxf(cam_pitch, PITCH_MIN)]
	var ease_ := 1.0 - exp(-5.5 * dt)
	_unlock_cam[0] = (_unlock_cam[0] as Vector3).lerp(goal[0], ease_)
	_unlock_cam[1] = lerpf(_unlock_cam[1], goal[1], ease_)
	_unlock_cam[2] = lerp_angle(_unlock_cam[2], goal[2], ease_)
	_unlock_cam[3] = lerpf(_unlock_cam[3], goal[3], ease_)
	return _unlock_cam


## Skipped on purpose: a person has held Jump for UNLOCK_HOLD ticks, from a press made while it plays.
func _unlock_skipped() -> bool:
	var held: Dictionary = _unlock.held
	for p in players:
		if BotBrain.is_bot(int(_devices.get(p.slot, 0))):
			continue
		if p.input.just(InputFrame.JUMP):
			held[p.slot] = 1
		elif p.input.is_held(InputFrame.JUMP) and held.has(p.slot):
			held[p.slot] = int(held[p.slot]) + 1
			if int(held[p.slot]) == 24:
				hud.flash("Keep holding Jump to skip", 1.2)
			if int(held[p.slot]) >= UNLOCK_HOLD:
				return true
		else:
			held.erase(p.slot)
	return false


func _tick_opening(dt: float) -> void:
	if not _unlock.is_empty():
		var t := float(_unlock.len) - _opening_t
		var skip_it := t > OPENING_SKIP and _unlock_skipped()
		_opening_t = 0.0 if skip_it else maxf(_opening_t - dt, 0.0)
		for p in players:
			p.input = InputFrame.empty()
			p.invuln = maxf(p.invuln, 0.05)  # (nothing gets at them while they can't move)
		if _opening_t == 0.0:
			_unlock_done()
			hud.end_boss_intro()
		else:
			_unlock_show(t + dt)
		return
	var skip := OPENING_TIME - _opening_t > OPENING_SKIP and players.any(
		func(p: MapPlayer) -> bool: return p.input.just(InputFrame.JUMP) and not BotBrain.is_bot(int(_devices.get(p.slot, 0))))
	_opening_t = 0.0 if skip else maxf(_opening_t - dt, 0.0)
	for p in players:
		p.input = InputFrame.empty()  # held still while it plays
	if _opening_t == 0.0:
		hud.end_boss_intro()
		hud.flash("Let's go!", 1.4, null, Color.GOLD)
		Sfx.play(&"start")
		_arrival = false


## Which way a camera looks as if everyone stood straight up (on a steep face it's turned with them: "ahead" is still
## the way the face goes up, not the sky).
static func level_look(cam: Camera3D) -> Vector3:
	return MapPlayer.frame_of(cam.get_meta(&"up", Vector3.UP)).transposed() * -cam.global_basis.z


## The up of a view following these players: theirs averaged, eased (presentation only).
static func view_up(who: Array, was: Vector3, dt: float) -> Vector3:
	var want := Vector3.ZERO
	for p: MapPlayer in who:
		if is_instance_valid(p):
			want += MapStacking.bottom_of(p).ground_up
	want = want.normalized() if want.length() > 0.1 else Vector3.UP
	var u := was.lerp(want, 1.0 - DetMath.exp(-4.0 * dt)).normalized()
	return want if u.dot(want) > 0.99999 else u


## Where a view from `eye` on `aim` is heard from (EARS_NEAR).
static func ear_spot(aim: Vector3, eye: Vector3) -> Vector3:
	var d := eye.distance_to(aim)
	return aim + (eye - aim) / maxf(d, 0.001) * minf(d, EARS_NEAR + maxf(d - EARS_USUAL, 0.0))


## Splitscreen: each view's own ears (MapSplit; none: one view again). The one listener goes to the first view's; Sfx
## plays a sound by another view as far off, and on the same side, as it is from that view's.
func hear_from(views: Array[Transform3D]) -> void:
	Sfx.ears = views
	if ears != null and not views.is_empty():
		ears.global_transform = views[0]


var _cam_up := Vector3.UP


func _update_camera(dt: float, snap: bool) -> void:
	var framed := _framed()
	var eyes := PackedVector3Array()  # (the 2D <-> 3D swap goes by the nearest player: Styles.swap_distance)
	for p: MapPlayer in players:
		if is_instance_valid(p):
			eyes.append(p.global_position)
	Styles.swap_eyes = eyes
	var box := AABB(framed[0].global_position, Vector3.ZERO)
	for p in framed:
		box = box.expand(p.global_position)
	var spread := maxf(box.size.x, box.size.z * 1.4)
	var target := box.get_center()
	var dist := clampf(21.0 + spread * 0.6, 21.0, 42.0)
	if not is_nan(course_yaw):  # the course camera: closer, lower, a little ahead of the group
		_course_camera(dt, snap)
		var ahead := Vector3(-DetMath.sin(cam_yaw), 0.0, -DetMath.cos(cam_yaw)) * (COURSE_AHEAD if framed.size() > 1 else COURSE_AHEAD_SOLO)
		var fight := arenas.fighting() if arenas != null else null
		var lean := 0.0
		if fight != null:  # (a boss fight: leaning toward the boss, flying high or not, not the way on)
			var to := Vector3(fight.at.x, target.y, fight.at.z) - target
			target += to * 0.28 + Vector3.UP * clampf(fight.at.y - target.y, 0.0, 8.0) * 0.3
			lean = Vector2(to.x, to.z).length() * 0.6
			ahead = Vector3.ZERO
		target += ahead
		dist = clampf(18.0 + maxf(box.size.x, box.size.z) * 0.75 + lean, 18.0, 38.0)
	var deep_race := game != null and game.mode == "race" and map.depth > map.width  # (a course running away from the
	# camera, an island's 3D level: no side-on stretch would hold the runners - followed, as an open arena)
	if game != null and (game.open or deep_race):  # an open arena (its own little island): followed as the islands are, everyone in view
		target = box.get_center()
		dist = clampf(20.0 + spread * 0.7, 20.0, 46.0)
		if game.tower_view(target.y):  # (up the lava's tower: side-on through its glass front, low, as the 2D tower)
			var k := 1.0 - DetMath.exp(-3.0 * dt)
			cam_yaw = lerp_angle(cam_yaw, 0.0, k)
			cam_pitch = lerpf(cam_pitch, TOWER_PITCH, k)
			target.x = game.tower_mid_x()
			dist = 30.0
	elif game != null:  # a party game: the whole arena in view, as the 2D one shows its whole level
		var mid := Vector3(map.width * MapData.CELL * 0.5, target.y, map.depth * MapData.CELL * 0.5)
		target = box.get_center().lerp(mid, 0.45)
		var span := game.view_span()  # (the arena's width and height, world units)
		if game.mode == "race":  # (a long course: a stretch of it round the runners, side-on, as the 2D race scrolls)
			span.x = minf(span.x, RACE_SPAN + box.size.x)
			mid.x = clampf(box.get_center().x, span.x * 0.5, map.width * MapData.CELL - span.x * 0.5)
		var aspect := maxf(get_viewport().get_visible_rect().size.aspect(), 0.3)
		var half_v := deg_to_rad(camera.fov * 0.5)
		var half_h := atan(tan(half_v) * aspect)
		dist = clampf(maxf(span.x * 0.5 / tan(half_h), span.y * 0.5 / tan(half_v)) + map.depth * MapData.CELL * 0.5,
			24.0, 90.0) / maxf(StageCamera.extra_zoom(), 0.1)
		target = Vector3(mid.x, game.view_mid_y(), mid.z)  # (the arena's middle: all of it, as in 2D)
	target.x = clampf(target.x, 2.0 if not is_nan(course_yaw) else 6.0, map.width * MapData.CELL - (2.0 if not is_nan(course_yaw) else 6.0))
	target.z = clampf(target.z, 2.0 if not is_nan(course_yaw) else 4.0, map.depth * MapData.CELL - 2.0)
	if snap:
		_cam_target = target
		_cam_dist = dist
	else:
		_cam_target = _cam_target.lerp(target, 1.0 - DetMath.exp(-4.0 * dt))
		_cam_dist = lerpf(_cam_dist, dist, 1.0 - DetMath.exp(-2.5 * dt))
	var at := _cam_target
	# (the camera zoom setting; it steps aside while a cinematic plays - the opening, a fast-travel
	# beam - so the shot frames what it's meant to, and eases back in after)
	var want_k := 1.0 if _opening_t > 0.0 or _beam != Beam.NONE else StageCamera.extra_zoom()
	_zoom_k = want_k if snap else lerpf(_zoom_k, want_k, 1.0 - DetMath.exp(-StageCamera.zoom_rate() * dt))
	var d := _cam_dist / _zoom_k * HitchLog.far
	var yaw := cam_yaw
	var show_view: Array = _unlock_view(float(_unlock.len) - _opening_t, dt) if not _unlock.is_empty() and _opening_t > 0.0 else []
	if not show_view.is_empty():
		at = show_view[0]
		d = show_view[1]
		yaw = show_view[2]
	elif _opening_t > 0.0 and _short_opening():
		var in_ := 0.0 if ArrivalMovie.on() else 1.0 - smoothstep(0.0, 1.0, clampf((1.0 - _opening_t / OPENING_TIME) / 0.8, 0.0, 1.0))
		d = _cam_dist * (1.0 + 0.7 * in_)
		yaw = cam_yaw + in_ * 0.55
	elif _opening_t > 0.0 and _arrival:
		# an island's arrival: high over the sea, circling the whole island (its mountains, its woods), then gliding
		# in low over the land and settling behind everyone on the spawn platform
		var u := clampf(1.0 - _opening_t / OPENING_TIME, 0.0, 1.0)
		var middle := Vector3(map.width * MapData.CELL * 0.5, 0.0, map.depth * MapData.CELL * 0.5)
		var far := maxf(map.width, map.depth) * MapData.CELL
		var glide := smoothstep(0.0, 1.0, clampf((u - 0.42) / 0.5, 0.0, 1.0))
		at = middle.lerp(_cam_target, glide)
		d = lerpf(far * 0.62, _cam_dist, glide)
		yaw = cam_yaw + (1.0 - glide) * (2.4 - u * 2.6)
	elif _opening_t > 0.0:
		# the opening: from high over the middle of the map, swinging round and down to the players
		var k := smoothstep(0.0, 1.0, clampf(1.0 - (_opening_t - 0.6) / (OPENING_TIME - 1.2), 0.0, 1.0))
		var middle := Vector3(map.width * MapData.CELL * 0.5, 0.0, map.depth * MapData.CELL * 0.5)
		at = middle.lerp(_cam_target, k)
		d = lerpf(maxf(map.width, map.depth) * MapData.CELL * 0.9, _cam_dist, k)
		yaw = (1.0 - k) * 0.9
	var pitch := maxf(cam_pitch, PITCH_MIN)  # (tilted further: it looks up from there, below)
	var gaze := maxf(PITCH_MIN - cam_pitch, 0.0)
	var sky := 0.0  # (how far drawn in to their head, looking up: 0 - 1)
	if gaze > 0.0 and _opening_t <= 0.0 and (game == null or game.open):
		sky = smoothstep(0.0, 1.0, clampf(gaze / SKY_IN, 0.0, 1.0))
		d = lerpf(d, SKY_DIST, sky)
		at += Vector3.UP * (SKY_HEAD * sky)
	var look_up := 0.0
	if not show_view.is_empty():
		pitch = show_view[3]
	elif _opening_t > 0.0 and _short_opening():
		pass
	elif _opening_t > 0.0 and _arrival:  # (looking down on the whole island, then tipping to the usual view)
		var u2 := clampf(1.0 - _opening_t / OPENING_TIME, 0.0, 1.0)
		var s2 := smoothstep(0.0, 1.0, clampf((u2 - 0.42) / 0.5, 0.0, 1.0))
		pitch = lerpf(deg_to_rad(38.0), cam_pitch, s2)
	elif _opening_t > 0.0:  # (it opens on the world's sky, low over the land, and tips down to the players)
		var s := smoothstep(0.0, 1.0, clampf(1.0 - (_opening_t - 0.6) / (OPENING_TIME - 1.2), 0.0, 1.0))
		pitch = lerpf(deg_to_rad(9.0), cam_pitch, s)
		look_up = (1.0 - s) * d * 0.32
	_cam_up = Vector3.UP if snap or game != null or _opening_t > 0.0 or _beam != Beam.NONE else view_up(framed, _cam_up, dt)
	var stand := MapPlayer.frame_of(_cam_up)  # (on a steep face the view turns with them: the face is its flat ground)
	var cam_at := at + stand * (Basis(Vector3.UP, yaw) * (Vector3(0, DetMath.sin(pitch), DetMath.cos(pitch)) * d))
	if (_opening_t <= 0.0 or not show_view.is_empty() or _short_opening()) and (game == null or game.open):  # (over hills and cliffs, the group never behind the ground)
		cam_at = _clear_of_ground(at + _cam_up * 0.5, cam_at, _cam_up)
	camera.global_position = cam_at
	camera.look_at(at + _cam_up * (0.5 + look_up), _cam_up)
	camera.set_meta(&"up", _cam_up)
	var ear_aim := at + _cam_up * 0.5
	var ear_d := cam_at.distance_to(ear_aim)
	if ears != null and ear_d > 0.001:
		ears.global_position = ear_spot(ear_aim, cam_at)
		ears.global_basis = camera.global_basis  # (left and right as the camera's)
	if gaze > 0.0 and _opening_t <= 0.0:  # (looking up past them: the sky)
		camera.rotate_object_local(Vector3.RIGHT, gaze)
	for p: MapPlayer in players:  # (drawn in to them: the figures right by the lens out of the way)
		if is_instance_valid(p):
			p.cam_hide = sky > 0.5 and (split == null or not split.active) and p.global_position.distance_to(cam_at) < SKY_HIDE
	var seen: Array[Vector3] = []  # (and trees and rocks in the way thinned, for each one it follows)
	for p: MapPlayer in framed:
		seen.append(p.global_position + Vector3(0, 0.7, 0))
	if not show_view.is_empty():
		seen.append(at + Vector3(0, 0.5, 0))
	var from := PackedVector3Array()
	from.resize(seen.size())
	from.fill(cam_at)
	MapBuilder.see_from(from, PackedVector3Array(seen))
	if split != null:
		split.update(_split_people(), _split_time(), dt)


## Splitscreen's time: an island, a level's 3D part, an open party arena - nothing else holding the camera.
func _split_time() -> bool:
	return (game == null or game.open or game.mode == "race") and _opening_t <= 0.0 and _beam == Beam.NONE and not _leaving


## Who splitscreen gives a window: this machine's own people, never bots - out of the game for now or not, so nobody's
## window comes and goes with a bubble or a knock-out.
func _split_people() -> Array[MapPlayer]:
	return players.filter(func(p: MapPlayer) -> bool:
		return is_instance_valid(p) and _is_mine(p.slot) and not BotBrain.is_bot(int(_devices.get(p.slot, 0))))


## Splitscreen: who a window with these players in follows: them, or if they're all out, the first one still in.
func watched(g: Array) -> Array:
	var here := g.filter(func(p: MapPlayer) -> bool: return not p.out)
	if not here.is_empty():
		return here
	for p in players:
		if not p.out:
			return [p]
	return g


## Splitscreen: where a window's camera aims and how far off it is for someone at `at` (`spread`: how far apart
## those in it are) looking `yaw` round: [target, distance, up the lava's tower]. As _update_camera's, for one.
func view_aim(at: Vector3, spread: float, yaw: float) -> Array:
	if game != null and game.open and game.tower_view(at.y):
		return [Vector3(game.tower_mid_x(), at.y, at.z), 30.0, true]
	if is_nan(course_yaw):
		return [at, clampf(21.0 + spread * 0.6, 21.0, 42.0), false]
	var lean := 0.0
	var fight := arenas.fighting() if arenas != null else null
	if fight != null and Vector2(fight.at.x - at.x, fight.at.z - at.z).length() < 40.0:  # (a boss fight: leaning toward the boss)
		var to := Vector3(fight.at.x, at.y, fight.at.z) - at
		at += to * 0.28 + Vector3.UP * clampf(fight.at.y - at.y, 0.0, 8.0) * 0.3
		lean = Vector2(to.x, to.z).length() * 0.6
	else:
		at += Vector3(-sin(yaw), 0.0, -cos(yaw)) * COURSE_AHEAD_SOLO
	return [at, clampf(18.0 + spread * 0.75 + lean, 18.0, 38.0), false]


## The course camera's height, so that it isn't down in the ground and the group isn't hidden behind a hill
## or a ledge: along the line from them to it, every point at least CAM_CLEAR over the ground (it rides up,
## still looking at them). Presentation only; eased so it doesn't jump at a ledge's edge.
var _cam_lift := 0.0

func _clear_of_ground(look: Vector3, cam: Vector3, up := Vector3.UP) -> Vector3:
	if cave != null and cave.contains(look):  # (down in the cave: the island's ground is all far overhead)
		_cam_lift = 0.0
		return cam
	var need := 0.0
	for i in range(3, 11):
		var t := float(i) / 10.0
		var pt := look.lerp(cam, t)
		var ground := map.surface_y(pt) if map.has_land(map.cell_of(pt).x, map.cell_of(pt).y) else -INF
		if ground == -INF:
			continue
		need = maxf(need, (ground + CAM_CLEAR - pt.y) * up.y / t)  # (out along the view's own up)
	var lift := need
	_cam_lift = lift if lift > _cam_lift else lerpf(_cam_lift, lift, 0.08)  # (up at once, down gently)
	return cam + up * _cam_lift


# ============================================================================
# HUD / cards / pause
# ============================================================================

## The title's place: the island's name, and the named area this machine's first player is in now (an open
## island's "areas": [name, x, z, radius in cells] - the nearest whose circle they're inside). Presentation only.
var _title_base := ""
var compass: MapCompass
var _card_compass := {}     # slot -> its small compass over the player's card (splitscreen: each view's own way)
const CARD_COMPASS_H := 30.0
var _crown_label: Label  # the tally's crown count (an island crown found bumps it)
var minimap: MapMinimap   # the live minimap (top right; where the views meet in splitscreen)
var split: MapSplit       # splitscreen: a window each for this machine's players
var underwater: MapUnderwater  # presentation: the underwater look for each view whose camera is under the water
var water_fx: MapWaterFx  # presentation: splashes and wakes on the water
var lenses: MapLens       # the players the camera isn't showing, in lenses at the screen's edge
const TOWER_PITCH := deg_to_rad(12.0)  # (the lava's tower: the camera low and side-on)
var _area := ""
var _area_t := 0.0


func _area_title(delta: float) -> void:
	_area_t -= delta
	if _area_t > 0.0 or hud == null or map == null:
		return
	_area_t = 0.25
	var areas: Array = map.places()
	if areas.is_empty():
		return
	var me: Node3D = null
	for p in players:
		if _is_mine(p.slot) and not BotBrain.is_bot(int(_devices.get(p.slot, 0))):
			me = p
			break
	if me == null:
		return
	var at := me.global_position / MapData.CELL
	var best := ""
	var best_d := INF
	for a: Variant in areas:
		if not a is Array or (a as Array).size() < 4:
			continue
		var d := Vector2(at.x - float(a[1]), at.z - float(a[2])).length()
		if d <= float(a[3]) and d / float(a[3]) < best_d:
			best_d = d / float(a[3])
			best = str(a[0])
	if best != _area:
		_area = best
		hud.set_title(_title_base + (" - " + best if best != "" else ""))


## The rest of the sea from an open island (MapScreen.LAYOUT): every other island as a low, simple shape where it
## lies, and the long plank bridges over the open water between this island's bridges and theirs. Scenery only:
## nothing stands on it (crossing a bridge is its crossing at the end, a pipe of kind "bridge").
func _build_horizon() -> void:
	var here: Variant = MapScreen.LAYOUT.get(str(map.path))
	if here == null or not map.has_relief() or in_section() or game != null:
		return
	MapScreen._maps[str(map.path)] = map  # (the full map draws this island as it is now: edits and all)
	MapScreen.refresh(str(map.path))  # (its picture, paths and places made afresh, ahead: _isles_warm)
	_isles_warm = false
	var root := Node3D.new()
	root.name = "Horizon"
	add_child(root)
	for p: String in MapScreen.LAYOUT:
		if p == str(map.path):
			continue
		var off: Vector2 = (MapScreen.LAYOUT[p] - (here as Vector2)) * MapData.CELL
		if off.length() > 1000.0:
			continue
		var other := MapScreen._island(p)
		if other == null:
			continue
		var mi := MapBuilder.silhouette(other, 3)
		if mi != null:
			mi.name = "FarIsland_" + p.get_file().get_basename()
			mi.position = Vector3(off.x, 0.0, off.y)
			root.add_child(mi)
		for n: Dictionary in map.nodes:  # this island's bridges to that one: the span between the two ends
			if str(n.get("kind", "")) != "bridge" or str(n.get("to", "")) != p:
				continue
			for o: Dictionary in other.nodes:
				if str(o.get("kind", "")) == "bridge" and str(o.get("to", "")) == str(map.path):
					var a := map.cell_top(map.node_cell(n))
					var b := other.cell_top(other.node_cell(o)) + Vector3(off.x, 0.0, off.y)
					var span := MapBuilder.bridge_span(a, b)
					span.name = "BridgeSpan_" + p.get_file().get_basename()
					root.add_child(span)
					_bridge_deck(a, b, n)


## A span's deck is solid (planks to walk out on, in short boxes along it: the collision is boxes square to the
## world), and walking out along it past BRIDGE_GO crosses it, as its gate does (_spans, _walk_bridges).
const BRIDGE_GO := 4.0
var _spans: Array = []  # [the bridge node, its start, its way (flat, unit), its length]


func _bridge_deck(a: Vector3, b: Vector3, n: Dictionary) -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var length := flat.length()
	if length < 0.5:
		return
	var dir := flat / length
	var y := maxf(a.y, 0.0)
	var body := StaticBody3D.new()
	body.name = "BridgeDeck"
	add_child(body)  # (straight under the map: MapCollide finds its boxes there)
	var steps := mini(ceili(length / 1.5), 40)  # (only the first stretch: past BRIDGE_GO it's crossed anyway)
	var diag := absf(dir.x) > 0.05 and absf(dir.z) > 0.05
	for i in steps:
		var mid := a + dir * (1.5 * (float(i) + 0.5))
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var across := 5.0 if not diag else 4.0
		box.size = Vector3(1.6 if absf(dir.x) > 0.5 or diag else across, 0.3, 1.6 if absf(dir.z) > 0.5 or diag else across)
		cs.shape = box
		cs.position = Vector3(mid.x, y + 0.12 - 0.15, mid.z)
		cs.set_meta(&"still", true)  # (it never moves: MapCollide works out its bounds once)
		body.add_child(cs)
	_spans.append([n, a, dir, length])


func _walk_bridges() -> void:
	if _leaving:
		return
	for sp: Array in _spans:
		var a: Vector3 = sp[1]
		var dir: Vector3 = sp[2]
		for p in players:
			if p.out or p.bubble:
				continue
			var off := p.global_position - a
			var along := off.x * dir.x + off.z * dir.z
			var side := absf(off.x * dir.z - off.z * dir.x)
			if along > BRIDGE_GO and along < float(sp[3]) and side < 3.0 and p.global_position.y > a.y - 1.0:
				_activate(sp[0], p)  # (as at its gate: over to the next island)
				return


## Which island a level's 3D part belongs to (Session.WORLDS): by the island's own level list, else by the
## level's number (the 3D levels are numbered after the campaign's); -1 for none.
func _section_island() -> int:
	var key := str(section.get("path", "")).get_slice("#", 0)
	var w := Session.world_index_of(key)
	if w < 0:
		var i := Session.index_of_path(key)
		if i >= 0:
			w = Session.world_of_level(i)
	return w


## A thin line between the tally's groups (coins | crowns | seeds), as the player cards' (with room either side).
## The island's caged sprouts (its map's cages and its cave's): {"kinds": [the sprout in each], "keys": [each
## cage's key in Session.map_taken]}.
func island_sprouts() -> Dictionary:
	var kinds: Array = []
	var keys: Array = []
	if map != null:
		for i in map.entities.size():
			var e: Dictionary = map.entities[i]
			if str(e.get("type", "")) == "captive":
				kinds.append(MapProps.captive_variant(e, map.node_cell(e)))
				keys.append("%s#entity#%d" % [map.path, i])
	if cave != null:
		kinds.append(cave.pet)
		keys.append(MapCave.cage_key(map))
	return {"kinds": kinds, "keys": keys}


## How many of the island's cages are open.
func island_sprouts_found() -> int:
	var n := 0
	for k: Variant in _island_cages:
		n += int(Session.map_taken.has(str(k)))
	return n


static func _divider() -> Control:
	var box := MarginContainer.new()
	box.add_theme_constant_override("margin_left", 10)
	box.add_theme_constant_override("margin_right", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# a light bar with a dark ink edge, so it reads over any plate colour
	var line := Panel.new()
	line.custom_minimum_size = Vector2(5, 38)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.95, 0.84, 0.9)
	sb.border_color = Color(0.08, 0.06, 0.1, 0.75)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.anti_aliasing = true
	line.add_theme_stylebox_override("panel", sb)
	box.add_child(line)
	return box


## The " : " between a top-bar icon and its number.
static func _colon() -> Label:
	var c := UiKit.text(26, UiKit.SUB_COLOR)
	c.text = ":"
	return c


## A count's "x" (as an old 3D platformer's HUD: the coin, x, how many): a little smaller than the number, bright.
static func _times() -> Label:
	var c := UiKit.text(22)
	c.text = "x"
	return c


func _build_hud() -> void:
	hud = Hud.new()
	hud.rim_at = _rim_at
	_mini = MiniPause.new(self)
	add_child(hud)
	hud.show_tally(false)
	var world_no := 0
	for w in Session.WORLDS.size():
		for lp in Session.WORLDS[w].levels:
			for n in map.nodes:
				if str(n.get("level", "")) == lp:
					world_no = w + 1
	var isle := Session.island_of_map(map.path, map.name) if map != null else -1
	_title_base = "WORLD %d : %s" % [world_no, map.name] if world_no > 0 else map.name
	if in_section():  # a level's 3D part: as its island's, "WORLD 2 : Frost Peaks - Icicle Ascent"
		isle = _section_island()
		if isle >= 0 and isle < Session.WORLDS.size():
			_title_base = "WORLD %d : %s - %s" % [isle + 1, str(Session.WORLDS[isle].name), map.name]
	hud.set_title(_title_base)
	if game == null:  # the island's globe in front of its name, its own colours (HudGlint)
		hud.set_title_icon(HudGlint.globe(hud, isle if isle >= 0 else world_no - 1))
	if game == null:  # the compass along the top (and the notices drop in under it); a level's 3D part has one too
		compass = MapCompass.new(self)
		compass.gather(map)
		hud.add_under_menus(CachedCanvas.new(compass))  # (each drawn into its own picture, made every other frame)
	if not in_section() and game == null:
		minimap = MapMinimap.new(self)
		minimap.gather(map)
		hud.add_under_menus(CachedCanvas.new(minimap))
	# the right corner: the team's coins and crowns and this island's seeds; the fruit, armor and scrolls found on a plate under them
	var tally_panel := Hud.corner_plates(-14.0, 12.0)
	var find_plate := Hud._plate()
	find_plate.size_flags_horizontal = Control.SIZE_SHRINK_END
	var find_row := HBoxContainer.new()
	find_row.add_theme_constant_override("separation", 8)
	find_plate.add_child(find_row)
	var coins_plate := Hud._plate()
	coins_plate.size_flags_horizontal = Control.SIZE_SHRINK_END
	tally_panel.add_child(coins_plate)
	tally_panel.add_child(find_plate)
	hud.add_cached(tally_panel)
	tally_panel.visible = game == null  # (a party game: the island's tallies aren't what it's about)
	if game == null:
		hud.avoid_top.append(tally_panel)  # (the top row of cards fits in beside it)
	var tally := HBoxContainer.new()
	tally.add_theme_constant_override("separation", 8)
	coins_plate.add_child(tally)
	# the team's coins (every wallet on the map, added up), first in the tally
	tally.add_child(HudGlint.team(hud, 40).slot)  # (a player's outline with a coin behind: everyone's coins)
	tally.add_child(_times())
	_bank_label = UiKit.text(28)
	_bank_label.text = "%d" % team_coins()
	tally.add_child(_bank_label)
	tally.add_child(_divider())
	# and the medals found on this save
	var medal_total := Session.crowns_total()  # (the levels', the islands' and the green crowns)
	var crowns := HudGlint.crowns(hud, 40)
	crowns.grow = 1.5  # (bigger than the plate's height: the crown sits level with its number)
	crowns.nudge = Vector2(0, -0.1)  # (its picture sits low in its frame: up, level with the other icons)
	tally.add_child(crowns.slot)
	tally.add_child(_times())
	var ml := UiKit.text(28)
	ml.text = "%d" % medal_total
	_crown_label = ml
	tally.add_child(ml)
	var seed_row := HBoxContainer.new()  # (after them, with a bar between)
	seed_row.add_theme_constant_override("separation", 8)
	seed_row.add_child(_divider())
	tally.add_child(seed_row)
	# the fruit of the Spirit and the Armor of God, and the verse scrolls on this island (or in this level)
	_gift_label = Hud.gifts_part(find_row)
	var scrolls := scroll_count()
	find_plate.visible = scrolls.y > 0
	find_row.add_child(_divider())
	find_row.add_child(HudGlint.scrolls(hud, 40).slot)
	find_row.add_child(_times())
	_scroll_label = UiKit.text(28)
	_scroll_label.text = "%d/%d" % [scrolls.x, scrolls.y]
	find_row.add_child(_scroll_label)
	var level_w: Node = section.get("world") if in_section() else null
	# this place's sprouts and green coins: a plate of their own just under the title, on the left -
	# "<sprout> Sprouts : 1/5 | <green coin> : 9/10"
	var sp := UiKit.text(28)  # (its sprouts freed, of how many)
	var sprout_kinds: Array = []
	var sprouts_on := false
	if level_w != null:
		sprout_kinds = Array(level_w.get("rescue_kinds"))
		sprouts_on = int(level_w.get("rescue_total")) > 0
	elif not in_section() and game == null:  # an island: its own cages (and its cave's)
		var cages := island_sprouts()
		_island_cages = cages.keys
		sprout_kinds = cages.kinds
		_sprout_label = sp
		sp.text = "%d/%d" % [island_sprouts_found(), _island_cages.size()]
		sprouts_on = sanctuary == null or _island_cages.size() > 0
	if _greens_total > 0 or sprouts_on:
		var under_plate := Hud._plate()
		under_plate.name = "GreenCoins"
		hud.set_under_title(under_plate)
		hud.name_first = true
		under_plate.visible = game == null
		var under_row := HBoxContainer.new()
		under_row.add_theme_constant_override("separation", 8)
		under_plate.add_child(under_row)
		if sprouts_on:
			var sprouts := HudGlint.sprouts(hud, sprout_kinds, 40)  # (each sprout caged here, fading in turn)
			sprouts.slot.name = "Sprouts"
			under_row.add_child(sprouts.slot)
			var sp_name := UiKit.text(22, UiKit.SUB_COLOR)
			sp_name.text = "Sprouts"
			under_row.add_child(sp_name)
			under_row.add_child(_colon())
			under_row.add_child(sp)
		if _greens_total > 0:
			if sprouts_on:
				under_row.add_child(_divider())
			under_row.add_child(HudGlint.coin(hud, CoinKinds.GREEN, 38).slot)
			under_row.add_child(_times())
			_green_label = UiKit.text(28)
			_green_label.text = "%d/%d" % [green_found(), greens_needed()]
			under_row.add_child(_green_label)
	var w := Session.island_of_map(map.path, map.name) if map != null else -1
	if in_section():  # (a level's 3D section: its level's island)
		w = _section_island()
	var sd_name := UiKit.text(22, UiKit.SUB_COLOR)  # "Pinecones : 12/24" and the seed: the ones out here, found of how many
	sd_name.text = MapMenus.seed_name(w) + "s"
	seed_row.add_child(sd_name)
	seed_row.add_child(_colon())
	var sl := UiKit.text(28)
	sl.text = "%d/%d" % [seed_found(), _seeds_total]
	_seed_label = sl
	seed_row.add_child(sl)
	var seed_key := "seed_" + str(Session.SEED_KINDS[maxi(w, 0)])
	_seed_icon = Hud._icon(Hud.model_icon(seed_key, seed_key), 42)  # (its 3D model once that's drawn: _hud_tick)
	_seed_icon.set_meta(&"key", seed_key)
	HudArt.smooth(_seed_icon)
	seed_row.add_child(_seed_icon)
	if sanctuary != null:  # (no seeds here, nor a shop to spend them in)
		seed_row.visible = false
	if level_w != null:  # a level's 3D part: its crowns, seeds and sprouts, as the level's own screen counts them
		_seed_label = null
		_level_tally = func() -> void:
			if not is_instance_valid(level_w):
				return
			var found := 0
			for got: Variant in level_w.get("medals"):
				found += int(bool(got))
			ml.text = "%d / 3" % found
			sl.text = "%d/%d" % [int(level_w.call(&"seed_found")), int(level_w.get("seeds_total"))]
			sp.text = "%d/%d" % [int(level_w.get("rescued")), int(level_w.get("rescue_total"))]
		_level_tally.call()
	hud.roster_cards(Session.roster)
	for p in players:
		hud.refresh_roster_card(p.slot, p.powers)
	var hints := Hud._plate()
	_hint_plate = hints
	hints.add_to_group(&"pad_hints")  # (TouchPad fades them out: its own buttons are there, and say what they do)
	hints.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hints.offset_left = 12
	hints.offset_top = -38
	hints.offset_bottom = -8
	hud.add_cached(hints)
	hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_row = HBoxContainer.new()
	_hint_row.add_theme_constant_override("separation", 4)
	hints.add_child(_hint_row)

	var travel_panel := Hud._plate()
	travel_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	travel_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	travel_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	travel_panel.offset_left = -14
	travel_panel.offset_right = -14
	travel_panel.offset_top = -38
	travel_panel.offset_bottom = -8
	travel_panel.add_to_group(&"pad_hints")
	hud.add_cached(travel_panel)
	_travel_plate = travel_panel
	_travel_row = HBoxContainer.new()
	_travel_row.add_theme_constant_override("separation", 4)
	travel_panel.add_child(_travel_row)
	_travel_ring = MiniMenu.Ring.new()
	_travel_ring.custom_minimum_size = Vector2(24, 24)
	_travel_ring.modulate.a = 0.0
	_travel_row.add_child(_travel_ring)
	travel_panel.visible = not in_section()  # (no fast travel out of a level's 3D part)
	_fill_tips()

	_card = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.12, 0.88)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(18)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.border_color = Color(1.0, 0.82, 0.25)
	style.set_border_width_all(3)
	_card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	_card.add_child(box)
	_card_label = UiKit.text(28)
	_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	box.add_child(_card_label)
	_card_level = LevelCard.new()
	_card_level.visible = false
	box.add_child(_card_level)
	_card_action = HBoxContainer.new()
	_card_action.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_action.add_theme_constant_override("separation", 6)
	box.add_child(_card_action)
	var mrow := HBoxContainer.new()
	mrow.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(mrow)
	for i in 3:
		var m := Hud._icon(Art.crown_icon(i + 1), 40)
		mrow.add_child(m)
		_card_medals.append(m)
	_card.visible = false
	hud.add_cached(_card)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_fade)


## The bottom tips' words and keys: whoever's P1 now (Session.lead_slot).
func _fill_tips() -> void:
	if _hint_row == null:
		return
	for row: HBoxContainer in [_hint_row, _travel_row]:
		for c in row.get_children():
			if c != _travel_ring:
				row.remove_child(c)
				c.queue_free()
	_add_player_one_action_hint(_hint_row, "pound", "grab", "Play")
	_add_player_one_action_hint(_hint_row, "pause", "pause", "Menu")
	_add_player_one_action_hint(_hint_row, "spin_map", "spin_map", "Spin")
	_add_player_one_action_hint(_hint_row, "storage", "storage", "Inventory")
	var title := UiKit.text(16, Color(0.88, 0.92, 1.0))
	title.text = "P%d Hold: %s" % [Session.lead_slot() + 1,
		"world" if (Session.world_number_of_map(map.path) > 0 or sanctuary != null) and not Session.map_test else "fast travel"]
	_travel_row.add_child(title)
	_add_player_one_bind(_travel_row, "prev", true)
	_add_player_one_bind(_travel_row, "next", true)
	if not Bindings.is_keyboard(_player_one_device()) and not Session.phone_web():
		var keyboard_label := UiKit.text(16, Color(0.88, 0.92, 1.0))
		keyboard_label.text = "keyboard"
		_travel_row.add_child(keyboard_label)
	_add_player_one_bind(_travel_row, "prev", false)
	_add_player_one_bind(_travel_row, "next", false)


func _player_one_device() -> int:
	if players.is_empty():
		return InputHub.KB_A
	return int(_devices.get(Session.lead_slot(), InputHub.KB_A))


func _add_player_one_bind(row: HBoxContainer, action: String, pad: bool, of_device := -100000) -> void:
	var own := _player_one_device() if of_device == -100000 else of_device
	var device := own if pad else (own if Bindings.is_keyboard(own) else InputHub.KB_A)
	if pad and Bindings.is_keyboard(device):
		return
	if not pad and Session.phone_web() and not Bindings.is_keyboard(own):
		return  # (a phone has no keyboard: its pad's buttons only - the strip stays clear of the P1 card)
	var b := Bindings.hint_bind(device, action, false)  # (walking about: E spins, R fast travels)
	if b >= 0:
		row.add_child(Hud.key_cap(Bindings.bind_name(device, b), 16))


## Does Grab also enter a location? Keyboards and Wii Remotes: on a pad it's RB, which is fast travel here.
static func grab_enters(device: int) -> bool:
	return Bindings.is_keyboard(device) or WiimoteBridge.is_virtual(device)


func _add_player_one_action_hint(row: HBoxContainer, pad_action: String, key_action: String, label: String, of_device := -100000) -> void:
	var device := _player_one_device() if of_device == -100000 else of_device
	if not Bindings.is_keyboard(device):
		_add_player_one_bind(row, key_action if grab_enters(device) and key_action == "grab" else pad_action, true, device)
	_add_player_one_bind(row, key_action, false, device)
	var text := UiKit.text(16, Color(0.88, 0.92, 1.0))
	text.text = label
	row.add_child(text)


## Who may start a level (or a minigame, or warp down a pipe): anyone, or only P1 with the
## "Anyone can start levels" rule off.
func may_start(p: MapPlayer) -> bool:
	return p.slot == Session.lead_slot() or bool(Session.rule("any_start")) or Session.only_bots()  # (online: the room's rule, the same on every machine)


func _update_card() -> void:
	var shown := ""
	var n := {}
	# one card, for one player: whoever stepped onto a place first keeps it till they step off,
	# then it's whoever else is standing on one (a person before a bot)
	var who: MapPlayer = null
	for p in players:
		if p.slot == _card_slot and not _own.is_open(p.slot):
			n = _node_under(p)
			if not n.is_empty():
				who = p
			break
	if who == null:
		for bots_too in [false, true]:
			for p in players:
				if (not bots_too and BotBrain.is_bot(int(_devices.get(p.slot, 0)))) or who != null or _own.is_open(p.slot):
					continue
				var m := _node_under(p)
				if not m.is_empty():
					who = p
					n = m
			if who != null:
				break
	if _opening_t > 0.0:  # (a scene: no card over it)
		who = null
	_card_slot = who.slot if who != null else -1
	if who != null:
		shown = "%s#%d" % [str(n.id), who.slot]
	if shown == _card_for:
		return
	_card_for = shown
	if shown == "":
		_card.visible = false
		return
	var text := ""
	var place := ""  # (its name, for the card that's laid out: LevelCard)
	var about := {}
	var action_text := ""
	var unlocked := map.is_unlocked(n)
	var show_medals := false
	match str(n.get("type", "")):
		"level":
			var path := str(n.get("level", ""))
			var data = Content.json(path)
			var title := str(data.get("name", "?")) if data is Dictionary else "?"
			about = {number = str(n.id), boss = bool(n.get("boss", false)), locked = not unlocked, solid = Session.is_three_d_level(path)}
			place = title
			if unlocked:
				var s: Dictionary = Session.stats.get(path, {})
				if not s.is_empty():
					about.best = float(s.get("best", 0.0))
					about.sprouts = int(s.get("rescued", 0))
				if Session.experimental():
					about.more = ["Light coins %d / 3     Dark coins %d / 3     Today: the %s version" % [Session.realm_coins_found(path, false),
						Session.realm_coins_found(path, true), "Dark" if Session.is_night() or (faith != null and faith.party_dark()) else "Light"]]
				action_text = "Play"
				show_medals = true
				for i in 3:
					_card_medals[i].modulate = Color.WHITE if Session.has_medal(path, i + 1) else Color(0.25, 0.25, 0.3, 0.8)
		"house":
			place = str(MapBuilder.HOUSE_NAMES.get(str(n.get("kind", "items")), "House"))
			about = {locked = not unlocked}
			action_text = "Open" if unlocked else ""
		"minigame":
			place = GameHuts.title_of(str(n.get("game", "")))
			about = {kind = "Minigame", locked = not unlocked}
			action_text = "Play" if unlocked else ""
		"pipe":
			text = _pipe_label(n) if unlocked else "This pipe is sealed..."
			action_text = "Warp" if unlocked else ""
			if in_section():
				text = "Back to the level"
				action_text = "Go"
		"start":
			text = map.name
	if place != "":
		_card_level.set_place(place, about)
	_show_card_text(text, show_medals, action_text, 0.0)


var _card_fade_t := 0.0  # a notice on the card ("P1 got Triple Jump!"): it fades away after NOTICE_FOR
const NOTICE_FOR := 10.0
const NOTICE_FADE := 0.6
var _card_sig := ""  # (what the card's button hint shows: the same again isn't built again)


func _show_card_text(text: String, medals := false, action_text := "", fade := NOTICE_FOR) -> void:
	_card_label.text = text
	_card_label.visible = text != ""
	_card_level.visible = text == ""
	if fade >= 0.0:  # (a notice fades away by itself; a place's card (fade 0) stays while you're on it)
		_card_fade_t = fade
		_card.modulate.a = 1.0
	var sig := "%s|%s|%d|%d|%s" % [action_text, str(_menu is MapMenus.Shop), _card_slot, int(_devices.get(_card_slot, 0)), str(Session.rule("any_start"))]
	if sig == _card_sig and _card_action.get_child_count() > 0:
		for m in _card_medals:
			m.visible = medals
		_card.visible = true
		return
	_card_sig = sig
	for child in _card_action.get_children():
		_card_action.remove_child(child)
		child.queue_free()
	_card_base_action = action_text
	if _menu is MapMenus.Shop and action_text != "":
		action_text = "Buy"  # (the same button buys what's picked)
	_card_shows_action = action_text
	if action_text.is_empty():
		_card_action.hide()
	else:
		# the button of whoever the card is for (or P1's, when only P1 can start levels)
		var by := _card_slot if _card_slot >= 0 and (bool(Session.rule("any_start")) or _card_base_action == "Open") else 0
		if BotBrain.is_bot(int(_devices.get(by, 0))):
			by = 0
		_add_player_one_action_hint(_card_action, "pound", "grab", action_text, int(_devices.get(by, _player_one_device())))
		var does := _card_action.get_child(-1) as Label
		if does != null:
			does.add_theme_color_override("font_color", Color("#a8f0a0"))
		_card_action.show()
	for m in _card_medals:
		m.visible = medals
	_card.visible = true
	_place_card()


const CARD_MIN := 0.55  # the smallest the notice card shrinks to, to fit between the HUD's pieces


## Splitscreen: where the small compasses on the players' cards are (the notice card keeps off them too).
func _card_compass_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for slot: int in _card_compass:
		var c: MapCompass = _card_compass[slot]
		var cc: Variant = c.get_meta(&"cache", null)
		var holder := (cc as Control) if cc != null else null
		if not c.visible or (holder != null and not holder.visible):
			continue
		var at: Vector2 = holder.position if holder != null else c.position
		out.append(Rect2(at, Vector2(c.wide, c.high + c.lane)))
	return out


## The minimap in splitscreen, and the little menus: what the card keeps off besides the HUD's own pieces.
func _card_menus() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var mm := minimap_rect()
	if mm.size.x > 1.0:
		out.append(mm)
	for d: Dictionary in _mini.menus.values():
		var m: MiniMenu = d.menu
		if is_instance_valid(m) and m.visible:
			var r := m.visual_rect()
			if r.size.y > 1.0:
				out.append(r)
	for d: Dictionary in _own.menus.values() if _own != null else []:
		if d.view != null:
			out.append((d.view as Control).get_rect())
	for c: Variant in hud._chips_by_slot.values():
		if c is Control and is_instance_valid(c) and (c as Control).is_visible_in_tree():
			out.append(Hud.card_rect(c))
	return out


## Where the minimap is on the screen (nothing: it isn't shown).
func minimap_rect() -> Rect2:
	if minimap == null or not is_instance_valid(minimap):
		return Rect2()
	var holder: Variant = minimap.get_meta(&"cache", null)
	var c := (holder as Control) if holder != null else (minimap as Control)
	return Rect2(c.position, minimap.size) if c.visible and minimap.visible else Rect2()


## The part of the screen player `slot` is seen in (all of it with one view), and who's seen there with them.
func view_rect(slot: int) -> Rect2:
	var size := get_viewport().get_visible_rect().size
	if split == null or not split.active:
		return Rect2(Vector2.ZERO, size)
	return split.cells[split.part_of(slot)]


func view_mates(slot: int) -> Array:
	return split.groups[split.part_of(slot)] if split != null and split.active and not split.groups.is_empty() else players


var _card_spot := Vector3(0, 0, 1)
var _card_spot_key := 0


## The best spot for a card of this `full` size in `area`, clear of `rects`: x, y and how big it's drawn (1 to CARD_MIN).
## Its bottom middle, `up` off the edge, as big as it goes there; else the nearest clear spot, at the biggest size with one.
static func card_spot(full: Vector2, area: Rect2, rects: Array[Rect2], up: float) -> Vector3:
	var sizes := [1.0, 0.9, 0.8, 0.7, 0.62, CARD_MIN]
	var most := (area.size.x - 16.0) / maxf(full.x, 1.0)
	var want := func(size: Vector2) -> Vector2: return Vector2(area.get_center().x - size.x * 0.5, maxf(area.end.y - size.y - up, area.position.y + 8.0))
	for s: float in sizes:
		var k := minf(s, most)
		var at: Vector2 = want.call(full * k)
		if s >= 0.7 and UiDodge.clear(Rect2(at, full * k), rects):
			return Vector3(at.x, at.y, k)
	for s: float in sizes:
		var k := minf(s, most)
		var size := full * k
		var from: Vector2 = want.call(size)
		var best := Vector2.INF
		for iy in 60:
			var y := from.y - iy * 16.0
			if y < area.position.y + 8.0:
				break
			for ix in 21:
				var x := from.x + (ix / 2 + ix % 2) * 24.0 * (1.0 if ix % 2 == 1 else -1.0)
				if x < area.position.x + 8.0 or x + size.x > area.end.x - 8.0:
					continue
				if (best == Vector2.INF or Vector2(x, y).distance_squared_to(from) < best.distance_squared_to(from)) and UiDodge.clear(Rect2(x, y, size.x, size.y), rects):
					best = Vector2(x, y)
		if best != Vector2.INF:
			return Vector3(best.x, best.y, k)
	var least := minf(CARD_MIN, most)  # (nowhere clear: the top of its part)
	return Vector3(area.get_center().x - full.x * least * 0.5, area.position.y + 8.0, least)


## Just above the bottom row of HUD cards, however big those are, and above any little pause or
## inventory menu that's open where it would be (it slides up out of the way, `dt` > 0, and back down).
func _place_card(dt := 0.0) -> void:
	if _card == null or not _card.visible:
		return
	if _card_fade_t > 0.0 and dt > 0.0:
		_card_fade_t -= dt
		_card.modulate.a = clampf(_card_fade_t / NOTICE_FADE, 0.0, 1.0)
		if _card_fade_t <= 0.0:
			_card.visible = false
			_card.modulate.a = 1.0
			return
	var full := _card.get_combined_minimum_size()
	_card.size = full
	var view := DisplayLayout.viewport_size(self)
	# In the part of the screen its player is seen in, over the bottom of it; clear of the player cards, hint bars,
	# compasses, the minimap and any little pause or inventory menu open there: as near there as it fits, a little
	# smaller if it must be. Worked out again only when one of those moves.
	var area := view_rect(_card_slot) if _card_slot >= 0 and _card_fade_t <= 0.0 else Rect2(Vector2.ZERO, view)
	var extra := _card_compass_rects()
	extra.append_array(_card_menus())
	var rects := UiDodge.solids(_card, extra)
	var key := [full, area, rects, hud.bottom_inset()].hash()
	if key != _card_spot_key:
		_card_spot_key = key
		_card_spot = card_spot(full, area, rects, 14.0 if area.end.y < view.y - 1.0 else maxf(hud.bottom_inset(), 78.0) + 8.0)
	var k := _card_spot.z
	var size := full * k
	var x := _card_spot.x
	var y := _card_spot.y
	_card.pivot_offset = Vector2.ZERO
	_card.scale = Vector2(k, k)
	var covered := false
	if hud._panel.visible:  # a menu (shop, house, pause, settings): under it, or over it; tucked away if neither fits
		var panel := Rect2(hud._panel.position, hud._panel.size)
		if Rect2(x, y, size.x, size.y).intersects(panel):
			if panel.end.y + 8.0 + size.y <= view.y - 4.0:
				y = panel.end.y + 8.0
			elif panel.position.y - size.y - 8.0 >= 4.0:
				y = panel.position.y - size.y - 8.0
			else:
				covered = true
	if _card_slot >= 0 and _mini.menus.has(_card_slot) and not UiDodge.clear(Rect2(_card_spot.x, _card_spot.y, size.x, size.y), rects):
		covered = true  # (a small part, its player's own menu filling it: away till that's closed)
	_card.modulate.a = move_toward(_card.modulate.a, 0.0 if covered else 1.0, maxf(dt, 0.02) * 8.0)
	if dt > 0.0 and _card.position.distance_to(Vector2(x, y)) > 0.5 and area.grow(4.0).encloses(Rect2(_card.position, size)):
		var to := _card.position.lerp(Vector2(x, y), 1.0 - exp(-14.0 * dt))  # (slides within its part; into another, at once)
		x = to.x
		y = to.y
	_card.position = Vector2(x, y)
	var want := "Buy" if _menu is MapMenus.Shop and _card_base_action != "" else _card_base_action
	if want != _card_shows_action:
		_show_card_text(_card_label.text, _card_medals[0].visible if not _card_medals.is_empty() else false, _card_base_action, -1.0)


## What MiniPause asks of its host.
func mini_options() -> Array[String]:
	return _pause_options()


## The power-up wheel's pick (InputFrame.swap): stored power-up `i` becomes `p`'s newest held one, and the one it
## takes over from goes into storage in its place (Session.swap_stored). Out here the power-ups held are
## Session.map_powers (and the queued ones), so they're all kept there from now on. Every machine, the same tick.
func wheel_swap(p: MapPlayer, i: int) -> bool:
	if p.bubble or p.out or game != null:
		return false
	var held: Array = Session.map_powers_for(p.slot)
	var r := Session.swap_stored(p.slot, i, held)
	if r.is_empty():
		return false
	held.erase(str(r[1]))
	held.append(str(r[0]))
	Session.map_powers[p.slot] = held
	Session.next_powers.erase(p.slot)
	if p.set_powers(held):
		hud.refresh_roster_card(p.slot, p.powers)
	Vfx.spawn("sparkle", p.global_position + Vector3.UP)
	return true


func mini_can_open(p: MapPlayer, kind: String) -> bool:
	if kind == "pause":
		return true
	return p.carrier == null  # (the inventory any time - running, in the air, crouched - but not while carried)


func mini_has_full_inventory() -> bool:
	return true


func mini_run(slot: int, option: String) -> void:
	if lockstep != null and option == "Controls":  # online: this machine's own page, the map carries on
		if _mini.is_local(slot):
			_open_net_controls(slot)
		return
	if option == "Map":  # (this machine's: everyone else plays on)
		_mini.close(slot)
		if _mini.is_local(slot):
			open_map()
		return
	if option == "Shop" or option == "Achievements":  # theirs alone (OwnMenus), the map carries on
		_mini.close(slot)
		_own.open(MapMenus.Shop.new(self, slot) if option == "Shop" else Awards.new(self, slot))
		return
	if lockstep != null and option == "Bots":  # online: this machine's own page; its changes go to everyone
		_mini.close(slot)
		if _mini.is_local(slot):
			_net_bots.open(slot)
		return
	if lockstep != null and option == "Drop out":  # (every machine, on the same tick)
		_mini.close(slot)
		drop_out(slot)
		return
	_mini.close_all()
	_open_pause(slot)
	_pause_sel = maxi(_pause_options().find(option), 0)
	_pause_run(option)
	if _menu != null:  # (straight from the little menu: back from it is back to the game, not the big one)
		_menu_from_pause = false
		_paused = false


## Online, the Controls page is this machine's alone (as in a level: World._open_net_controls).
var _net_rebind: RebindPage = null
var _net_rebind_device := 0


func _open_net_controls(slot: int) -> void:
	if _net_rebind != null:
		return
	_net_rebind_device = int(_devices.get(slot, 0))
	_net_rebind = RebindPage.new(RebindPage.device_for(slot))
	add_child(_net_rebind)
	_net_rebind.changed.connect(_draw_net_controls)
	lockstep.muted[_net_rebind_device] = true
	_hub.prime(_net_rebind_device)
	_draw_net_controls()


func _draw_net_controls() -> void:
	if _net_rebind != null:
		hud.panel_device = _net_rebind_device
		hud.show_panel(_net_rebind.title(), _net_rebind.lines(), _net_rebind.selected_line(), _net_rebind.note_count())


func _net_controls_step() -> void:
	if _net_rebind == null:
		return
	if InputFrame.steps(_hub.poll(_net_rebind_device), _net_rebind.nav):
		_net_rebind.queue_free()
		_net_rebind = null
		if lockstep != null:
			lockstep.muted.erase(_net_rebind_device)
		hud.hide_panel()
	else:
		_draw_net_controls()


func mini_needs_confirm(option: String) -> bool:
	return option == "Drop out"  # (press it twice: it's for good)


func mini_full(slot: int, kind: String) -> void:
	if lockstep != null and kind == "inv":  # online: theirs alone (OwnMenus), the map carries on
		_mini.close(slot)
		_own.open(MapMenus.Inventory.new(self, slot))
		return
	_mini.close_all()
	if kind == "pause":
		_open_pause(slot)
	else:
		_open_menu(MapMenus.Inventory.new(self, slot))


func mini_apply(slot: int) -> void:
	on_cosmetics_changed(slot)


func _open_pause(slot: int) -> void:
	_paused = true
	_pause_by = slot
	_pause_sel = 0
	_settings_open = false
	_close_controls()
	Sfx.play(&"pause")
	_draw_pause()


func _pause_options() -> Array[String]:
	var options: Array[String] = ["Resume", "Chat", "Shop", "Achievements", "Controls", "Bots"]  # (online, Bots is your own page)
	options.append("Graphics")  # (yours: the screen and how everything looks; under Bots, over Settings)
	options.append("Settings")  # (online too: yours, changed on your machine only)
	options.append("Game rules")  # (online: the host's; the host's changes count from the next round)
	if MapScreen.LAYOUT.has(str(map.path)) and not in_section() and game == null:
		options.insert(1, "Map")  # (every island: a pad's and a phone's way in, M on a keyboard)
	if players.size() > 1:
		options.append("Drop out")  # (as in a level's pause menu)
	if in_section() and _has_side_on():
		options.insert(1, "Back to the level")
	if faith != null:
		options.append("The Good News")  # (the road to salvation, a page at a time)
	options.append("Back to island editor" if Session.map_test else "Back to lobby")
	return options


func _draw_pause() -> void:
	hud.panel_device = int(_devices.get(_pause_by, -100000))  # (taps on the menu press for whoever paused)
	if _controls_open and _rebind != null:
		hud.show_panel(_rebind.title(), _rebind.lines(), _rebind.selected_line(), _rebind.note_count())
	elif _settings_open:
		hud.show_panel(SettingsRows.title(), SettingsRows.lines(), _settings_sel)
	else:
		hud.show_panel("Paused (%s)" % Session.tag_of(_pause_by), _pause_options(), _pause_sel)


func _pause_input() -> void:
	for p in players:
		if p.slot == _pause_by:
			InputFrame.steps(p.input, func(f: InputFrame) -> bool:
				p.input = f
				if _paused and _menu == null:
					_pause_step()
				return not _paused)
			return


func _pause_step() -> void:
	for p in players:
		if p.slot != _pause_by:
			continue
		var f := p.input
		if _controls_open:
			if _rebind == null or _rebind.nav(f):
				_close_controls()
				_draw_pause()
			return
		var dir := signi(roundi(f.move_y))
		var moved: bool = dir != 0 and dir != int(_menu_axis.get(p.slot, 0))
		_menu_axis[p.slot] = dir
		var side := signi(roundi(f.move_x))
		var side_edge: bool = side != 0 and side != int(_menu_side.get(p.slot, 0))
		_menu_side[p.slot] = side
		if _settings_open:
			var back := _settings_sel == SettingsRows.count()
			if moved:
				_settings_sel = wrapi(_settings_sel + dir, 0, SettingsRows.count() + 1)
				Sfx.play(&"ui_move")
			elif f.just(InputFrame.BACK) or f.just(InputFrame.PAUSE) or (back and f.just(InputFrame.JUMP)):
				_settings_open = false
				Sfx.play(&"ui_back")
			elif not back and (side_edge or f.just(InputFrame.JUMP)):
				SettingsRows.change(_settings_sel, side if side != 0 else 1)
				Sfx.play(&"ui_confirm")
			else:
				return  # (nothing changed: no redraw. Rebuilding the 30-row panel every tick was what made it choppy)
			_draw_pause()
			return
		if f.just(InputFrame.PAUSE) or f.just(InputFrame.BACK):
			_close_pause()
			return
		if moved:
			_pause_sel = wrapi(_pause_sel + dir, 0, _pause_options().size())
			Sfx.play(&"ui_move")
			_draw_pause()
		if f.just(InputFrame.JUMP):
			_pause_run(_pause_options()[_pause_sel])


## What a row of the pause menu does (the big one's, or a little one's).
func _pause_run(option: String) -> void:
	match option:
		"Resume": _close_pause()
		"Map":
			_close_pause()
			open_map()
		"Shop":
			_open_menu(MapMenus.Shop.new(self, _pause_by), true)
		"Achievements":
			_open_menu(Awards.new(self, maxi(_pause_by, 0)), true)
		"Chat":
			var by := int(_devices.get(_pause_by, InputHub.KB_A))
			_close_pause()
			Chat.open(by)
		"The Good News":
			_open_menu(GoodNews.new(self, maxi(_pause_by, 0)), true)
		"Controls":
			_open_controls()
		"Bots":
			_open_menu(MapMenus.Bots.new(self, maxi(_pause_by, 0)), true)
		"Settings", "Game rules", "Graphics":
			SettingsRows.group = SettingsRows.PAGES[option]
			_settings_open = true
			_settings_sel = 0
			Sfx.play(&"ui_confirm")
			_draw_pause()
		"Drop out":
			var who := _pause_by
			_close_pause()
			drop_out(who)
		"Back to the level":
			_close_pause()
			leave_section("")
		"Back to island editor":
			Sfx.play(&"ui_confirm")
			Session.from_map = false
			Session.map_test = false
			Session.map_unlock_all = false
			_transition(Creator.scene_for("island"))  # (the creation tool, on its Island tab)
		_:
			Sfx.play(&"ui_confirm")
			Session.from_map = false
			Session.map_powers.clear()
			_transition("res://scenes/lobby.tscn")


func _close_pause() -> void:
	_paused = false
	_settings_open = false
	_close_controls()
	hud.hide_panel()
	Sfx.play(&"ui_back")


func _open_controls() -> void:
	_close_controls()
	_rebind = RebindPage.new(RebindPage.device_for(_pause_by), [
		"Map directions are movement-only; jump, crouch and pound use separate bindings.",
		"Grab stacks; grab again throws. Hold Up for a high arc.",
		"Hold Grab to catch or pass to a teammate ahead; dots show the path.",
		"Jump or Spin dismounts; Storage opens your inventory (power-ups, looks, hats, trails); Jump mid-throw gets control back.",
		"Grounded full towers launch together.",
		"Pads: RB plus a direction grabs; stationary RB fast-travels.",
	], "Choose an action, then press its new key or button.")
	add_child(_rebind)
	_rebind.changed.connect(func() -> void: _draw_pause())
	_controls_open = true
	_draw_pause()


func _close_controls() -> void:
	_controls_open = false
	if _rebind != null:
		_rebind.queue_free()
		_rebind = null


func _open_menu(menu: MapMenu, from_pause := false) -> void:
	_close_menu_view()
	_menu = menu
	_menu_from_pause = from_pause
	_menu_axis.clear()
	_menu_side.clear()
	_menu_view = menu.make_view()
	if _menu_view != null:
		hud.hide_panel()
		_card.visible = false
		_card_for = ""
		hud.add_child(_menu_view)
	_draw_map_menu()


func _draw_map_menu() -> void:
	if _menu == null:
		return
	if _menu_view != null:
		_menu_view.call("refresh")
	else:
		if _menu.has_method(&"warm"):
			_menu.call(&"warm")
		var owner_slot: Variant = _menu.get("slot")
		hud.panel_device = int(_devices.get(int(owner_slot), -100000)) if owner_slot != null else -100000
		hud.show_panel(_menu.title(), _menu.lines(), _menu.selected(), 0, _menu.icons(), _menu.kept_rows() if _menu.has_method(&"kept_rows") else Vector2i.ZERO)


func _close_menu_view() -> void:
	if _menu_view != null:
		_menu_view.queue_free()
		_menu_view = null


func _menu_input() -> void:
	if _menu == null:
		return
	var owner_slot: int = _menu.owner_slot()
	for p in players:
		if p.slot != owner_slot:
			continue
		if InputFrame.steps(p.input, _menu.step):
			var done: bool = _menu is MapMenus.Bots and (_menu as MapMenus.Bots).page.done
			_menu = null
			_close_menu_view()
			if done:
				_menu_from_pause = false
				_close_pause()
			elif _menu_from_pause:
				_menu_from_pause = false
				_paused = true
				_draw_pause()
			else:
				hud.hide_panel()
		else:
			_draw_map_menu()
		return


## P1 holding LB / RB (Q / R): the ring fills, and at TRAVEL_HOLD everyone's off to the previous / next
## world. True when it went off this tick.
func _tick_travel(dt: float, grab_used: Dictionary) -> bool:
	if in_section():
		return false  # (no fast travel out of a level's section)
	var p0: MapPlayer = null
	var lead := Session.lead_slot()
	for p in players:
		if p.slot == lead:
			p0 = p
	var dir := 0
	if p0 != null:
		dir = 1 if p0.input.is_held(InputFrame.NEXT) else (-1 if p0.input.is_held(InputFrame.PREV) else 0)
	if dir == 0:
		_travel_t = 0.0
		_travel_dir = 0
		_travel_spent = false
	else:
		if dir != _travel_dir:
			_travel_dir = dir
			_travel_t = 0.0
			_travel_spent = false
		if grab_used.has(lead):
			_travel_spent = true  # (that press grabbed someone: it was a grab, not a fast travel)
		if _travel_spent:
			_travel_t = 0.0
		else:
			_travel_t += dt
	_show_travel_ring()
	if dir != 0 and not _travel_spent and _travel_t >= TRAVEL_HOLD:
		_travel_t = 0.0
		_travel_spent = true
		_show_travel_ring()
		if faith != null and faith.blocked(p0):
			return false  # (a heavy heart: repent and do something good first)
		_fast_travel_world(p0, dir)
		return true
	return false


func _show_travel_ring() -> void:
	if _travel_ring == null:
		return
	var k := clampf((_travel_t - TRAVEL_SHOW) / (TRAVEL_HOLD - TRAVEL_SHOW), 0.0, 1.0)
	_travel_ring.modulate.a = 1.0 if _travel_t > TRAVEL_SHOW else 0.0
	if not is_equal_approx(_travel_ring.value, k):
		_travel_ring.value = k
		_travel_ring.queue_redraw()


## The campaign's worlds you've got to (their first level unlocked), in order.
static func open_worlds() -> Array[int]:
	var out: Array[int] = []
	var first := 0
	for k in Session.WORLDS.size():
		if first < Net.unlocked() or Session.map_unlock_all:
			out.append(k)
		first += (Session.WORLDS[k].levels as Array).size()
	return out


## Everyone beams to the previous / next world you've got to (wrapping round). A map of your own (not
## one of the campaign's): from spot to spot on it instead, as fast travel always did.
func _fast_travel_world(player: MapPlayer, direction: int) -> void:
	var w := Session.world_number_of_map(map.path) - 1
	if sanctuary != null:  # (from the pets' island: back to World 1, or on to the furthest you've got)
		map_travel("res://maps/world_1.json" if direction < 0 else str(MapScreen.LAYOUT.keys()[open_worlds()[-1]]))
		return
	if w < 0 or Session.map_test:
		_fast_travel(player, direction)
		return
	var open := open_worlds()
	if open.size() < 2 or not open.has(w):
		hud.flash("Clear %s to fast travel to the next world" % str(Session.WORLDS[w].name), 1.8, null, Hud.BAD)
		Sfx.play(&"ui_back")
		return
	var to: int = open[wrapi(open.find(w) + direction, 0, open.size())]
	_beam_world = str(Session.WORLDS[to].get("map", "res://maps/world_%d.json" % (to + 1)))
	hud.flash("Off to %s!" % str(Session.WORLDS[to].name), 1.4, null, Color.GOLD)
	_beam = Beam.UP
	_beam_t = 0.0
	for p in players:
		p.beam_k = 0.0
		MapBeam.spawn(self, p.global_position - Vector3(0, MapPlayer.FEET, 0), true,
			Session.look_color(Session.color_index_of(p.slot)))
		Vfx.spawn("warp", p.global_position, p.color)
	_tick_beam(0.0)
	Sfx.play(&"dismount", player.global_position)


func _fast_travel(player: MapPlayer, direction: int) -> void:
	if player.slot != 0:
		return
	var open_nodes: Array[Dictionary] = []
	for n in map.nodes:
		if map.is_unlocked(n):
			open_nodes.append(n)
	if open_nodes.size() < 2:
		return

	var nearest := 0
	var nearest_distance := INF
	for i in open_nodes.size():
		var center := map.cell_top(map.node_cell(open_nodes[i]))
		var distance := Vector2(player.global_position.x - center.x, player.global_position.z - center.z).length_squared()
		if distance < nearest_distance:
			nearest = i
			nearest_distance = distance
	_beam_target = open_nodes[wrapi(nearest + direction, 0, open_nodes.size())]
	_beam = Beam.UP
	_beam_t = 0.0
	for p in players:
		p.beam_k = 0.0
		MapBeam.spawn(self, p.global_position - Vector3(0, MapPlayer.FEET, 0), true,
			Session.look_color(Session.color_index_of(p.slot)))
		Vfx.spawn("warp", p.global_position, p.color)
	_tick_beam(0.0)
	Sfx.play(&"dismount", player.global_position)


## Into a stump, as a little show (in the sim: every machine runs it on the same ticks, and leaves on the same one).
## They run up to its side, plant their hands on the rim and vault up onto it, land, throw their arms up - and the
## stump sucks them down like a tube (THWOMP), their pets hopping in after them one by one.
const STUMP_RIM := 1.08   # (MapBuilder: the cut log's top, over its cell)
const DIVE_RUN := 0.26    # to its side
const DIVE_PLANT := 0.40  # hands on the rim, knees bent
const DIVE_VAULT := 0.70  # up and over onto the top
const DIVE_LAND := 0.84   # landed, squashed
const DIVE_CHEER := 1.34  # arms up (the last bit: a crouch, winding up)
const DIVE_PULL := 1.42   # stretched up tall on their toes...
const DIVE_SINK := 1.66   # ...and gone, down the tube
const DIVE_TIME := 2.3    # the pets have hopped in after them: off to the next island


func _start_dive(n: Dictionary, p: MapPlayer) -> void:
	p = MapStacking.bottom_of(p)  # (a stack goes in as one: its bottom climbs up with them all, then down they slide)
	var centre := map.cell_top(map.node_cell(n))
	var flat := Vector3(centre.x - p.global_position.x, 0.0, centre.z - p.global_position.z)
	var dir := flat.normalized() if flat.length() > 0.05 else Vector3(p.face_dir.x, 0.0, p.face_dir.z).normalized()
	if dir.length_squared() < 0.5:
		dir = Vector3(0, 0, -1)
	var on_top := p.global_position.y - MapPlayer.FEET > centre.y + STUMP_RIM * 0.6
	_dive = {"p": p, "t": DIVE_VAULT if on_top else 0.0, "from": p.global_position, "centre": centre,
		"r": 0.66 * MapBuilder.node_scale(map, "pipe"), "dir": dir, "land_from": p.global_position,
		"riders": MapStacking.tower_above(p).size()}
	_dive.extra = Player.warp_extra(int(_dive.riders) + 1)
	hud.hide_panel()
	for q in players:
		q.velocity = Vector3.ZERO
		q.input = InputFrame.empty()
	p.diving = true
	p.dive_centre = centre
	p.dive_r = float(_dive.r)
	_dive.more = _gather(p, Vector3(centre.x - dir.x * float(_dive.r), centre.y + MapPlayer.FEET, centre.z - dir.z * float(_dive.r)), dir, DIVE_SINK - 0.1 + float(_dive.extra), 1.15, true)
	for c in _crowd:
		(c.p as MapPlayer).dive_r = p.dive_r
		(c.p as MapPlayer).dive_centre = centre
	if on_top:
		Sfx.play(&"jump", p.global_position)


## `at` was passed this tick.
static func _passed(t: float, dt: float, at: float) -> bool:
	return t >= at and t - dt < at


func _tick_dive(dt: float) -> void:
	var t: float = float(_dive.t) + dt
	_dive.t = t
	var p: MapPlayer = _dive.p
	_update_camera(dt, false)
	if not is_instance_valid(p):
		_dive = {}
		_transition(MAP_SCENE)
		return
	var sunk: float = DIVE_SINK + float(_dive.extra)
	var c: Vector3 = _dive.centre
	var dir: Vector3 = _dive.dir
	var side := Vector3(-dir.z, 0.0, dir.x)
	var r: float = _dive.r
	var from: Vector3 = _dive.from
	var rim_y := c.y + STUMP_RIM
	var top := Vector3(c.x, rim_y + MapPlayer.FEET, c.z)
	var edge := Vector3(c.x - dir.x * (r + 0.34), from.y, c.z - dir.z * (r + 0.34))
	var hands := [Vector3(c.x, rim_y, c.z) - dir * (r - 0.12) + side * 0.3,
		Vector3(c.x, rim_y, c.z) - dir * (r - 0.12) - side * 0.3]
	for q in players:
		q.velocity = Vector3.ZERO
		q.input = InputFrame.empty()
	_tick_crowd(t, dt, Vector3(c.x, rim_y - 1.6 + MapPlayer.FEET, c.z), false, rim_y)
	p.face_dir = dir
	p.dive_grip = []
	p.dive_k = Vector2.ONE
	p.dive_spin = 0.0
	p.dive_face_cam = false
	if t < DIVE_RUN:  # (a quick run up to its side)
		var f := t / DIVE_RUN
		p.global_position = from.lerp(edge, f)
		p.dive_pose = "run"
		p.dive_f = f * 1.5
	elif t < DIVE_PLANT:  # (hands slapped down on the rim, knees bending to spring)
		var f := (t - DIVE_RUN) / (DIVE_PLANT - DIVE_RUN)
		p.global_position = edge
		p.dive_pose = "crouch"
		p.dive_f = f
		p.dive_grip = hands
		p.dive_k = Vector2(1.0 + 0.12 * f, 1.0 - 0.18 * f)
		if _passed(t, dt, DIVE_RUN):
			Sfx.play(&"grab", p.global_position)
	elif t < DIVE_VAULT:  # (up and over: pushing off the rim with both hands, legs swung through)
		var f := (t - DIVE_PLANT) / (DIVE_VAULT - DIVE_PLANT)
		var e := f * f * (3.0 - 2.0 * f)
		p.global_position = edge.lerp(top, e) + Vector3.UP * 0.8 * 4.0 * f * (1.0 - f)
		p.dive_pose = "jump"
		p.dive_f = f
		if f < 0.5:
			p.dive_grip = hands
		p.dive_k = Vector2(0.88, 1.16).lerp(Vector2.ONE, f)
		_dive.land_from = p.global_position
		if _passed(t, dt, DIVE_PLANT):
			Sfx.play(&"jump", p.global_position)
			Vfx.spawn("dust_land", edge - Vector3(0, MapPlayer.FEET, 0), p.color)
	elif t < DIVE_LAND:  # (down on top with a squash)
		var f := (t - DIVE_VAULT) / (DIVE_LAND - DIVE_VAULT)
		p.global_position = (_dive.land_from as Vector3).lerp(top, minf(f * 2.0, 1.0))
		p.dive_pose = "land"
		p.dive_f = f
		var s := DetMath.sin(PI * f)
		p.dive_k = Vector2(1.0 + 0.3 * s, 1.0 - 0.32 * s)
		if _passed(t, dt, DIVE_VAULT):
			Sfx.play(&"land", p.global_position)
			Vfx.spawn("dust_land", top - Vector3(0, MapPlayer.FEET, 0), p.color)
	elif t < DIVE_CHEER:  # (arms up to the camera: ta-da! - then a wind-up crouch)
		var f := (t - DIVE_LAND) / (DIVE_CHEER - DIVE_LAND)
		p.global_position = top
		p.dive_pose = "dance_cheer"
		p.dive_f = minf(f * 1.6, 0.999)
		p.dive_face_cam = true
		var pop := DetMath.sin(PI * minf(f * 3.0, 1.0))
		p.dive_k = Vector2(1.0 - 0.08 * pop, 1.0 + 0.12 * pop)
		if f > 0.72:
			var w := (f - 0.72) / 0.28
			p.dive_k = Vector2(1.0 + 0.16 * w, 1.0 - 0.22 * w)
		if _passed(t, dt, DIVE_LAND):
			Sfx.play(&"pop", p.global_position, 1.3)
			Vfx.spawn("sparkle", top + Vector3.UP * 0.9, p.color)
	elif t < DIVE_PULL:  # (whoosh: up tall on their toes, arms straight up)
		var f := (t - DIVE_CHEER) / (DIVE_PULL - DIVE_CHEER)
		p.global_position = top + Vector3.UP * 0.16 * f
		p.dive_pose = "dance_cheer"
		p.dive_f = 0.999
		p.dive_face_cam = true
		p.dive_k = Vector2(1.0 - 0.22 * f, 1.0 + 0.3 * f)
	elif t < sunk:  # (sucked down the tube: squeezed thin, spun, and not drawn once all of them is under the rim)
		var f := (t - DIVE_PULL) / (sunk - DIVE_PULL)
		p.global_position = top + Vector3.UP * 0.16 - Vector3.UP * (3.4 + MapStacking.HEAD_OFFSET * int(_dive.riders)) * f * f
		p.dive_pose = "dance_cheer"
		p.dive_f = 0.999
		p.dive_face_cam = true
		p.dive_k = Vector2(0.78 - 0.36 * f, 1.3 - 0.3 * f)
		p.dive_spin = f * f * TAU * 1.5
		p.dive_gone = p.global_position.y - MapPlayer.FEET + MapPlayer.DIVE_HEIGHT * p.dive_k.y < rim_y
		if _passed(t, dt, DIVE_PULL):
			Sfx.play(&"stump_thwomp", Vector3(c.x, rim_y, c.z))
	else:  # (in: the pets hop in after them - MapFollowers)
		p.dive_gone = true
		p.dive_pose = "dance_cheer"
		p.dive_pets_t = t - sunk
		if _passed(t, dt, sunk):
			Vfx.spawn("smoke_ring", Vector3(c.x, rim_y + 0.1, c.z), p.color)
			Vfx.spawn("poof", Vector3(c.x, rim_y + 0.3, c.z), p.color)
	_bring_riders(p, rim_y)
	if t >= DIVE_TIME + float(_dive.extra) + maxf(float(_dive.more) - 0.1, 0.0):
		_dive = {}
		Session.map_stacks = StackSync.chains(players)  # (they come out of the other one as they went in)
		_transition(MAP_SCENE)


## Out of a stump on arrival (the dive the other way round, in the sim): one after another each player is shot up
## out of it - stretched thin, spinning - arcs over and lands with a squash on their spot round it, their pets
## flying out after them (MapFollowers._pop_out).
const POP_FIRST := 0.35   # the island's up: a beat, then the first one out
const POP_GAP := 0.22     # between two players (closer with a crowd)
const POP_FLY := 0.62     # out of the rim and down on their spot
const POP_LAND := 0.18    # the squash
const POP_PET_AT := MapFollowers.POP_PET_AT  # (their pets' own flights: MapFollowers)
const POP_PET_GAP := MapFollowers.POP_PET_GAP
const POP_PET_FLY := MapFollowers.POP_PET_FLY


func _start_pop() -> void:
	var n := _pop_pending
	_pop_pending = {}
	var c := map.cell_top(map.node_cell(n))
	var gap := minf(POP_GAP, 1.6 / maxf(players.size(), 1))
	var land := {}
	var at := {}
	var up := {}
	var end := 0.0
	var turn := 0
	for p in players:
		if not p.popping:  # (one placed by the stump already has their spot: wherever they stand now)
			p.pop_land = p.global_position
	for p in players:
		if p.carried != null and p.carrier == null:
			_fit_stack(p, p.pop_land)  # (whoever there's no room for on top lands on their own spot)
	var order: Array[MapPlayer] = []
	for p in players:  # (a stack's shot out as one, in its bottom's turn)
		if p.carrier == null:
			order.append(p)
			order.append_array(MapStacking.tower_above(p))
	for p in order:
		var base := MapStacking.bottom_of(p)
		if p == base:
			at[p.slot] = POP_FIRST + turn * gap
			turn += 1
			up[p.slot] = 0.0
		else:
			at[p.slot] = at[base.slot]
			up[p.slot] = float(up[p.carrier.slot]) + MapStacking.HEAD_OFFSET
			p.pop_land = base.pop_land
		land[p.slot] = p.pop_land
		var pets: int = (Session.parade.get(p.slot, []) as Array).size()
		var done := float(at[p.slot]) + maxf(POP_FLY + POP_LAND, POP_PET_AT + maxi(pets - 1, 0) * POP_PET_GAP + POP_PET_FLY)
		end = maxf(end, done)
		p.global_position = Vector3(c.x, c.y + STUMP_RIM - 1.2 + MapPlayer.FEET, c.z)
		p.velocity = Vector3.ZERO
		p.dive_gone = true
		p.popping = true
		p.pop_pets_t = -1.0
		p.dive_centre = c
		p.dive_pose = "jump"
	_pop = {"t": 0.0, "centre": c, "land": land, "at": at, "up": up, "end": end + 0.1}


## Takes off the top of `base`'s stack whoever there's no room for with it stood at `at` (its middle). Who came off.
func _fit_stack(base: MapPlayer, at: Vector3) -> Array[MapPlayer]:
	if collide == null:
		collide = MapCollide.new(self, null, true)
	collide.adopt()
	var off: Array[MapPlayer] = []
	var high := at.y - MapPlayer.FEET
	for r in MapStacking.tower_above(base):
		high += MapStacking.HEAD_OFFSET
		if not off.is_empty() or not collide.clear_at(at.x, high, at.z, MapPlayer.BODY_HEIGHT):
			off.append(r)
	for r in off:
		MapStacking.detach(r, Vector3.ZERO)
	return off


func _tick_pop(dt: float) -> void:
	var t: float = float(_pop.t) + dt
	_pop.t = t
	var c: Vector3 = _pop.centre
	var rim_y := c.y + STUMP_RIM
	var hole := Vector3(c.x, rim_y - 1.2 + MapPlayer.FEET, c.z)
	var high := Vector3(c.x, rim_y + 5.2, c.z)  # (the curve's pull: straight up out of the tube, then over)
	for p in players:
		p.velocity = Vector3.ZERO
		p.input = InputFrame.empty()
		if not _pop.at.has(p.slot):
			continue  # (dropped in meanwhile: they're where they landed)
		var u := (t - float(_pop.at[p.slot])) / POP_FLY
		var to: Vector3 = _pop.land[p.slot]
		var on := Vector3.UP * float(_pop.up[p.slot])  # (up on a stack: together in the tube, and on their head as they fly)
		p.dive_spin = 0.0
		p.dive_k = Vector2.ONE
		p.pop_pets_t = maxf(t - float(_pop.at[p.slot]), -1.0) if u >= 0.0 else -1.0
		if u < 0.0:
			continue
		if u < 1.0:  # (flying: a quadratic curve from inside the stump, up through `high`, down onto their spot)
			var a := (1.0 - u) * (1.0 - u)
			var b := 2.0 * u * (1.0 - u)
			p.global_position = hole * a + high * b + to * (u * u) + on * minf(u * 2.5, 1.0)
			p.dive_gone = p.global_position.y - MapPlayer.FEET + MapPlayer.DIVE_HEIGHT < rim_y
			p.dive_pose = "jump" if u < 0.5 else "fall"
			p.dive_f = u
			p.dive_k = Vector2(0.62, 1.45).lerp(Vector2.ONE, minf(u * 2.5, 1.0))
			p.dive_spin = (1.0 - u) * (1.0 - u) * TAU * 1.5
			var flat := Vector3(to.x - c.x, 0.0, to.z - c.z)
			if flat.length_squared() > 0.01:
				p.face_dir = flat.normalized()
			if _passed(t, dt, float(_pop.at[p.slot])) and p.carrier == null:
				Sfx.play(&"cannon", Vector3(c.x, rim_y, c.z), 1.15)
				Vfx.spawn("smoke_ring", Vector3(c.x, rim_y + 0.1, c.z), p.color)
				Vfx.spawn("poof", Vector3(c.x, rim_y + 0.4, c.z), p.color)
		elif u < 1.0 + POP_LAND / POP_FLY:  # (down with a squash)
			var f := (u - 1.0) * POP_FLY / POP_LAND
			p.global_position = to + on
			p.dive_gone = false
			p.dive_pose = "land"
			p.dive_f = f
			var sq := DetMath.sin(PI * f)
			p.dive_k = Vector2(1.0 + 0.3 * sq, 1.0 - 0.32 * sq)
			if _passed(u, dt / POP_FLY, 1.0) and p.carrier == null:
				Sfx.play(&"land", to)
				Vfx.spawn("dust_land", to - Vector3(0, MapPlayer.FEET, 0), p.color)
		else:
			p.global_position = to + on
			p.dive_gone = false
			p.dive_pose = ""
	_update_camera(dt, false)
	if t >= float(_pop.end):
		for p in players:
			p.dive_gone = false
			p.dive_pose = ""
			p.dive_spin = 0.0
			p.dive_k = Vector2.ONE
			p.popping = false
			p.pop_pets_t = -1.0
			if _pop.land.has(p.slot):
				p.last_safe = _pop.land[p.slot]
				p.global_position = p.last_safe + Vector3.UP * float(_pop.up[p.slot])
		_pop = {}
		_start_unlock()  # (back out of the stump after a first clear: what it opened, once everyone's out)


func _tick_beam(dt: float) -> void:
	_beam_t += dt
	match _beam:
		Beam.UP:
			for p in players:
				p.beam_k = clampf(_beam_t / BEAM_UP_TIME, 0.0, 1.0)
			if _beam_t >= BEAM_UP_TIME and _beam_world != "":  # (off to another world: its map, from its Start)
				Session.map_path = _beam_world
				Session.map_return = {}
				Session.map_arrive = "#cine"  # (arriving on the new island's cinematic, at its spawn platform)
				_beam_world = ""
				_transition(MAP_SCENE)
				return
			if _beam_t >= BEAM_UP_TIME:
				var origin := players[0].global_position
				var land := map.nearest_ground(map.node_cell(_beam_target))
				var target := MapBuilder.stand_spot(map, _beam_target) if land == map.node_cell(_beam_target) else map.cell_top(land)
				var reach := MapCheck.walkable(map, land)  # (everyone keeps their place around P1, on land they can walk from)
				for p in players:
					var offset := p.global_position - origin
					offset.y = 0.0
					p.global_position = map.safe_spot(target + offset, p.slot, 1.2, reach)
					p.velocity = Vector3.ZERO
					p.last_safe = p.global_position
					p.coyote_t = 0.0
					p.buffer_t = 0.0
					MapBeam.spawn(self, p.global_position - Vector3(0, MapPlayer.FEET, 0), false,
						Session.look_color(Session.color_index_of(p.slot)))
					Vfx.spawn("warp", p.global_position, p.color)
				followers.teleport()
				_beam = Beam.FLY
				_beam_t = 0.0
		Beam.FLY:
			if _beam_t >= BEAM_FLY_TIME:
				_beam = Beam.DOWN
				_beam_t = 0.0
		Beam.DOWN:
			var remaining := 1.0 - clampf(_beam_t / BEAM_DOWN_TIME, 0.0, 1.0)
			for p in players:
				p.beam_k = remaining
			if _beam_t >= BEAM_DOWN_TIME:
				_beam = Beam.NONE
				_beam_t = 0.0
				for p in players:
					p.beam_k = 0.0
				_card_for = ""
				hud.flash("Fast traveled to %s" % str(_beam_target.id), 1.4)
				_beam_target = {}
	_update_camera(dt, false)


func _nearest_node(position: Vector3) -> String:
	var best := ""
	var distance := INF
	for n in map.nodes:
		if not map.is_unlocked(n):
			continue
		var center := map.cell_top(map.node_cell(n))
		var d := Vector2(position.x - center.x, position.z - center.z).length_squared()
		if d < distance:
			best = str(n.id)
			distance = d
	return best


func _fade_in() -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.45)


func _transition(scene: String) -> void:
	_leaving = true
	twins.keep()
	hud.hide_panel()
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.4)
	if lockstep != null:
		Net.world_finished(scene)  # every machine gets here on the same tick; the host moves everyone on
		return
	tw.tween_callback(func() -> void: Loading.go(scene))


# ============================================================================
# Coin kinds (CoinKinds): green coins (ten here, a green crown for them all) and blue coins (a blue switch's)
# ============================================================================

var _greens_total := 0          # this place's green coins (a level's 3D part: its level's, all its parts)
var _greens_run := 0            # (bits) found this visit, out on an island
var _green_crown_out := false   # the green crown's out (or taken) this visit
var _green_label: Label         # the tally's count of them
var _scroll_label: Label        # ...and of the verse scrolls
var _gift_label: Label          # ...and of the fruit of the Spirit and the Armor of God, together


## The verse scrolls here, found of how many: the island's (MapFaith), a level's 3D part its level's, or the ones placed
## on an island of your own.
func scroll_count() -> Vector2i:
	var lw := _level_world()
	if lw != null:
		return Vector2i(int(lw.call(&"scrolls_found")), int(lw.get(&"scrolls_total")))
	var n := faith.scrolls_here() if faith != null else Vector2i.ZERO
	if map != null and game == null:
		for e: Variant in map.entities:
			if e is Dictionary and str((e as Dictionary).get("type", "")) == "scroll":
				n += Vector2i(int(Session.faith_scroll(map.path, 7 + clampi(int((e as Dictionary).get("n", 1)), 1, 8))), 1)
	return n


func _coinish(c: Dictionary) -> bool:
	return str(c.get("kind", "coin")) in ["coin", "green", "blue"]


## The level whose 3D part this is (World), or null out on an island.
func _level_world() -> Node:
	var lw: Variant = section.get("world") if in_section() else null
	return lw if lw != null and is_instance_valid(lw) else null


## Where this place's green coins are kept in the save: a level's file, or the island's map.
func green_place() -> String:
	var lw := _level_world()
	if lw != null:
		return str(lw.call(&"green_place"))
	return CoinKinds.place_of_map(map.path) if map != null and map.path != "" else ""


func has_green(n: int) -> bool:
	var lw := _level_world()
	if lw != null:
		return bool(lw.call(&"has_green", n))
	return _greens_run & (1 << (n - 1)) != 0 or Session.has_green(green_place(), n)


func green_found() -> int:
	var c := 0
	for i in CoinKinds.GREEN_PER_PLACE:
		c += int(has_green(i + 1))
	return c


func greens_needed() -> int:
	return mini(CoinKinds.GREEN_PER_PLACE, _greens_total) if _greens_total > 0 else CoinKinds.GREEN_PER_PLACE


var _seeds_total := 0  # the seeds laid out here (an island's own; a level's 3D part counts its level's)


## The seeds here are kept as the green coins are: by the level's file, or the island's map.
func has_seed(n: int) -> bool:
	var lw := _level_world()
	return bool(lw.call(&"has_seed", n)) if lw != null else Session.has_seed(green_place(), n)


func seed_found() -> int:
	return mini(Session.seed_count(green_place()), _seeds_total)


## After the build: count them, show the ones found before see-through, and bring the green crown back out where
## the last one was if a save found them all but left before taking it.
func _greens_setup() -> void:
	var lw := _level_world()
	_greens_total = int(lw.get(&"greens_total")) if lw != null else 0
	var last: Dictionary = {}
	for c in _coins:
		if str(c.get("kind", "")) != "green":
			continue
		if lw == null:
			_greens_total += 1
		if has_green(int(c.n)):
			(c.node as Sprite3D).modulate.a = 0.45
		if last.is_empty() or int(c.n) > int(last.n):
			last = c
	var place := green_place()
	if lw != null:
		_green_crown_out = bool(lw.get(&"_green_crown_out"))
	if place != "" and not last.is_empty() and not _green_crown_out and not Session.has_green_crown(place) \
			and green_found() >= greens_needed():
		_spawn_green_crown((last.node as Node3D).position)


func _spawn_green_crown(at: Vector3) -> void:
	_green_crown_out = true
	var lw := _level_world()
	if lw != null:
		lw.set(&"_green_crown_out", true)
	var sp := Sprite3D.new()
	sp.texture = Art.crown_icon(CoinKinds.GREEN_CROWN)
	sp.pixel_size = 0.016
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.position = at + Vector3(0, 0.15, 0)
	add_child(sp)
	if Styles.models("items"):
		var m := CrownGet.green_crown_3d()
		if not m is Sprite3D:
			sp.add_child(m)
			sp.layers = 0
		else:
			m.free()
	Vfx.ambient(sp, "secret_hat")
	Vfx.spawn("sparkle", at)
	_coins.append({"node": sp, "key": "", "kind": "green_crown"})


## A green coin, the green crown or a blue coin taken by `p` (its node's already gone).
func _take_special_coin(c: Dictionary, p: MapPlayer) -> void:
	var at: Vector3 = (c.node as Node3D).position
	match str(c.kind):
		"green":
			var n := int(c.n)
			var lw := _level_world()
			var text := ""
			var crown := false
			if lw != null:  # a level's 3D part: the level's own count
				var was := bool(lw.get(&"_green_crown_out"))
				text = str(lw.call(&"green_got", n, p.slot))
				crown = bool(lw.get(&"_green_crown_out")) and not was
			else:
				var fresh := not has_green(n)
				_greens_run |= 1 << (n - 1)
				Session.add_green(green_place(), n)
				text = "Green coin!  (%d / %d)" % [green_found(), greens_needed()]
				if fresh and green_found() >= greens_needed() and not _green_crown_out \
						and not Session.has_green_crown(green_place()):
					crown = true
					text = "All the green coins! A green crown appeared!"
			Sfx.play(&"coin", at, CoinKinds.pitch(CoinKinds.GREEN))
			Vfx.spawn("sparkle", at, -1, {scale = 1.1})
			hud.flash(text, 1.6, Art.icon(CoinKinds.GREEN), Color(0.4, 0.9, 0.45))
			if crown:
				_spawn_green_crown(at)
				Sfx.play(&"secret", at)
		"green_crown":
			Session.add_green_crown(green_place())
			Sfx.play(&"medal", at)
			hud.flash("Green crown!", 1.8, Art.crown_icon(CoinKinds.GREEN_CROWN), Hud.GOOD)
			if _crown_label != null and is_instance_valid(_crown_label):
				_crown_label.text = "%d" % Session.crowns_total()
			p.cheer_t = MapPlayer.CHEER_TIME
			CrownGet.start_3d_green(self, p, at, MapPlayer.CHEER_TIME)
		"blue":
			Session.add_coins(p.slot, 1)
			Session.save_economy_soon()
			Sfx.play(&"coin", at, CoinKinds.pitch(CoinKinds.BLUE))
			if blue_left(int(c.set)).is_empty():  # the whole set in time: a 1-UP
				for th in things.things:
					if str(th.type) == "blue_switch" and int(th.entity.get("set", 1)) == int(c.set):
						th.on = true  # (done: it stays down)
						th.cd = 0.0
						th.hold = 0.0
				hud.set_blue_timer(0.0)
				Session.lives[p.slot] = Session.lives_of(p.slot) + 1
				Sfx.play(&"one_up", at)
				hud.flash("All the blue coins! 1-UP for %s!" % Session.tag_of(p.slot), 2.0, Art.icon("power_1up"), Hud.GOOD)


## The blue coins of set `s` still out.
func blue_left(s: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in _coins:
		if str(c.get("kind", "")) == "blue" and int(c.get("set", 1)) == s:
			out.append(c)
	return out


## A blue switch (MapThings) pressed, or its time up: set `s`'s coins real (`on`) or back to outlines. False when
## there are none left to switch on.
func blue_switch(s: int, on: bool) -> bool:
	var left := blue_left(s)
	if left.is_empty():
		return false
	for c in left:
		c.on = on
		var sp := c.node as Sprite3D
		var look := CoinKinds.BLUE if on else CoinKinds.GHOST
		sp.texture = Art.icon(look)
		sp.set_meta(&"icon", look)
		MapBuilder.coin_model(sp, on and Styles.models("items"))
	if on:
		hud.flash("Blue coins! Grab them all!", 1.4, Art.icon(CoinKinds.BLUE), Color(0.45, 0.7, 1.0))
	else:
		hud.set_blue_timer(0.0)
		hud.flash("Time's up! The blue coins faded.", 1.6, Art.icon(CoinKinds.GHOST), Hud.INFO)
	return true
