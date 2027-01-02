class_name World extends Node2D

## Runs one stage. The whole simulation happens in _physics_process in a fixed
## order with players sorted by slot and entities by id:
##   inputs -> platforms -> players (timers, grabs, carried, free) -> contacts
##   -> stack sync -> other entities -> player/entity interactions -> hazards
##   -> goal / deaths / respawns -> camera.
## Only InputFrames feed the simulation. Online, a Lockstep supplies every
## slot's frames and this only steps a tick once all of them have arrived.

enum State { PLAYING, PAUSED, RESULTS }

const KIND_CYCLE: Array[String] = ["speed", "jump", "triple_jump", "star"]
## The new worlds' ? blocks hand out their own power-ups too.
const THEME_POWERS := {
	"west": ["lasso", "speed", "spurs", "star"], "pirate": ["cutlass", "jump", "parrot", "star"],
	"desert": ["ankh", "speed", "sun_disc", "star"], "alien": ["blaster", "jump", "moon_boots", "star"],
	"castle": ["fire_flower", "jump", "hammer", "star"], "cave": ["claws", "speed", "magnet", "star"],
	"snow": ["jetpack", "jump", "triple_jump", "star"],
}
## Every power-up's name, for toasts and menus.
const POWER_NAMES := {"speed": "Speed Boots", "jump": "Spring Shoes", "triple_jump": "Triple Jump", "star": "Star",
	"1up": "1-UP", "wings": "Dragon Wings", "lasso": "Lasso", "spurs": "Spurs", "cutlass": "Cutlass", "parrot": "Parrot",
	"ankh": "Ankh", "sun_disc": "Sun Disc", "blaster": "Blaster", "moon_boots": "Moon Boots",
	"bubbles": "Bubble Blaster", "bow": "Bow", "fire_flower": "Fire Flower", "hammer": "Hammer",
	"claws": "Climbing Claws", "jetpack": "Jetpack", "magnet": "Coin Magnet", "twin": "Twin Berry"}
var _art_backdrop: Array[Node] = []  # the sky and backdrop layers (redrawn when the art style changes)
const ACTIVE_RANGE := 2600.0     # entities closer than this to the camera run
const SLEEP_RANGE := 3400.0      # ...and freeze again past this
const SPIN_REACH := 62.0
const SPIN_HIT_TIME := 0.3       # a spin attacks during its first 0.3 s
const WARP_FOLLOW := 3.0         # others get this long to follow someone down a pipe

## Optional input source: func(slot: int, tick: int) -> Vector3(move_x, move_y, held_mask).
## The headless tests set it; online play sets it to Lockstep.input_for.
var input_provider := Callable()
var tick_count := 0
## (what a MapMenu calls the tick: a 2D hub's house games roll by it, the same on every machine)
var tick: int:
	get:
		return tick_count
## A 2D hub's house (hub_door.gd) open: everyone holds still while its owner plays it (MapMenus).
## Wall-clock cost of the last simulated tick (diagnostics only, never read by gameplay).
var tick_usec := 0
## tests/perf_probe.gd: the tick's parts timed (usec summed per part name) while this is on.
static var laps_on := false
static var laps: Dictionary = {}
static var _lap_t := 0


## (the island's tick uses these too)
static func lap_start() -> void:
	_lap_t = Time.get_ticks_usec()


## (a part inside another, timed on its own: shown beside the laps, not added to the tick)
static func sub(part: String, since: int) -> void:
	laps["  ." + part] = int(laps.get("  ." + part, 0)) + Time.get_ticks_usec() - since


static func _lap(part: String) -> void:
	var now := Time.get_ticks_usec()
	laps[part] = int(laps.get(part, 0)) + now - _lap_t
	_lap_t = now
## The online round driving this stage (scripts/net/lockstep.gd), null in local play.
var lockstep: Lockstep = null
## Tests: called with the next scene's path instead of changing scenes.
var on_leave := Callable()

var level: Level
var level_key := ""               # save-file key ("" when playtesting from the editor)
var from_editor := false
var digs: PetDigs = null           # its buried treasure (a pet with a good nose finds it)
var players: Array[Player] = []
var entities: Array[Entity] = []
var camera: StageCamera
## Online every machine has its own camera, following its own players (couch play shares one: there's
## one screen). Every machine runs all of them - they feed the game: what wakes up, who's off on their
## own, a minigame's edges - and draws through its own (`camera`). In local play it's {0: camera}.
var cams: Dictionary = {}       # peer -> StageCamera
var _groups: Dictionary = {}    # peer -> who its camera framed this tick
var _peer_by_slot: Dictionary = {}  # slot -> its machine (online)
var hud: Hud
var state := State.PLAYING
var elapsed := 0.0
var goal_x := INF
var arena_rect := Rect2()
var boss_intro := 0.0  # seconds of a boss arena's intro left: players held, the boss frozen (BOSS_INFO)
var _intro_boss: Entity = null
## Each boss's intro card: name, title, theme (tools/make_music.py), the move it shows off.
const BOSS_INFO := {
	"boss_blob": ["The Blob King", "Ruler of the Ooze", "boss_blob", "jump"],
	"boss_golem": ["The Frost Golem", "The Glacier That Walks", "boss_golem", "throw"],
	"boss_phantom": ["The Phantom King", "Lord of the Haunted Halls", "boss_phantom", "cast"],
	"boss_skeleton": ["The Skeleton King", "He Who Rattles Back", "boss_skeleton", "throw"],
	"boss_dragon": ["The Sky Dragon", "Terror of the Roost", "boss_dragon", "breath"],
	"boss_bull": ["El Toro", "The Wildest Thing in the West", "boss_bull", "paw"],
	"boss_captain": ["Captain Cannonbeard", "Scourge of the Seven Seas", "boss_captain", "fire"],
	"boss_pharaoh": ["The Pharaoh", "Undying King of the Sands", "boss_pharaoh", "cast"],
	"boss_ufo": ["The Zorb Mothership", "Visitors, Most Unfriendly", "boss_ufo", "beam"],
	"boss_chicken": ["King Clucksworth", "Ruler of the Roost, Most Fowl", "boss_chicken", "flap"],
}
var coins := 0
var pvp_kos: Dictionary = {}       # PvP: slot -> knock-outs scored on other players
var speedrun := false              # Speedrun mode: the clock waits for the first input, Back restarts
var _run_started := false
var _ghost_rec := PackedVector2Array()  # P1's path this run (GhostRunner), saved if it's a best
var medals := [false, false, false]
var rescued := 0
var rescue_total := 0
var rescue_kinds: Array[int] = []  # which sprout is in each of the level's cages (presentation: the HUD's icon)
var room := Rect2()               # the bonus room the group is in (empty: the main level)
var minigame: Minigame = null     # versus rules when the level is a minigame
var minigame3d := false           # ...played in its 3D section (MapGame runs the rules; minigame keeps the scores)
var lives_on := false             # NSMBW lives + bubbles (not in minigames or editor playtests)
var coin_meter := 0               # coins toward the next team 1-up (carried between levels)
var followers: Followers          # rescued sprouts trailing the players (presentation only)

var _hub := InputHub.new()
var _devices: Dictionary = {}     # slot -> device
var _missing: Array[int] = []     # slots whose controller is unplugged
var _ents_node: Node2D
var _actors: Node2D
var _fx: Node2D
var _next_id := 0
var _ch_now: Dictionary = {}      # channel -> true, read this tick
var _ch_next: Dictionary = {}     # channel -> true, written this tick
var _bosses_down: Dictionary = {}
var _popped_cells: Dictionary = {}
var _checkpoint_pos := Vector2.ZERO
var _finish_order: Array[int] = []
var _countdown := 0.0
var _results_t := 0.0
var _results_skip := 0.0   # Jump goes on once it's down to this (a moment to see it first)
var stack_goal := false  # the first one at the goal was in a stack (Remix mode's "All in a stack")
var _podium := false     # Party Night's last screen is up
var _pause_by := -1
var _pause_sel := 0
var _menu_axis: Dictionary = {}   # slot -> last vertical direction (menu edge detection)
var _popped := 0
var _provided_prev: Dictionary = {}  # slot -> held mask (for input_provider frames)
var _offline: Array[int] = []     # online: slots whose frames carry InputFrame.OFFLINE
var _waiting := 0                 # online: frames spent waiting for remote input
var _last_beep := 0               # sound only: last countdown second that beeped
var _shake := 0.0                 # presentation only
var _settings_open := false       # offline pause submenu
var _mini: MiniPause              # the small pause and inventory pop-ups (local play)
var _wheels := {}                 # slot -> PowerWheel: this machine's players' power-up wheels, open
var _bots_only := false          # ...opened from the little menu: back from it is back to the game
var _bots_page: BotsPage          # the pause menu's Bots page, while it's open
var _controls_open := false       # the Controls page (_rebind: see and change the bindings)
var _inv_menu: MapMenu = null  # (or Awards) the world map's full inventory, over the paused level
var _own: OwnMenus = null    # online: each player's own full inventory, nobody else stopping (OwnMenus)
var _inv_view: Control = null
var _rebind: RebindPage = null
var _confirm := ""                # a pause option waiting for its second press ("Restart level")
var _idle_pads: Dictionary = {}   # devices not playing (yet): device -> true once primed
## Online: each player's slot in the lockstep (Lockstep's own numbering for the round, which doesn't
## move up when someone drops out the way the game's slots do) - and the drop-ins asked for here.
var _wire: Dictionary = {}
var _joining: Dictionary = {}     # device -> true: asked the host to drop in (Net.roster_event)
var _net_bots: NetBots            # online: this machine's own Bots page
var _settings_sel := 0
var _menu_side: Dictionary = {}   # slot -> last horizontal direction (settings edge detection)
var _fx_rng := RandomNumberGenerator.new()
var _look_fx := Vector2.ZERO
var _warp_from: Entity = null     # group warp in progress: the pipe they went down...
var _warp_to: Entity = null       # ...and the one they come out of
var _warp_t := 0.0
## A 3D section (a world map file the group plays inside this level, portal3d.gd): while it runs, this
## level is held exactly as it was - every child switched off and hidden - and the section, a WorldMap,
## runs under it on the same ticks and the same online round, then hands back (end_section).
const SECTION_SCENE := "res://scenes/map.tscn"
var section: Node = null          # the WorldMap being played, or null
var _section_hold: Array = []     # [node, process_mode, visible or null] for each child held still
var _section_env: Array = []      # WorldEnvironments taken out meanwhile (the map has its own)
var _section_from := ""           # the portal they went in by
var _section_saved := {}          # Session state the section borrows (its taken coins, power-ups)
var _section_taken := {}          # what's been taken in this level's sections (coins, ? blocks, bosses)
var _section_ops: Array = []      # drop-ins and drop-outs the section made, replayed here after
var _section_roster: Array = []   # the roster as it went in (the replay starts from it)
var _section_settings: Array = [] # settings changed meanwhile (applied on the way back)
## Read ahead with the level, so the swap into 3D is instant: no loading screen, just the pipe and a fade.
var _section_scene: PackedScene
var _room_entry := Vector2.ZERO   # where the group came into the current bonus room
var _wipe_t := 0.0                # the whole team is down: time until the retry / game over
var _game_over := false
var _out_seen: Dictionary = {}    # slot -> true once "P2 is out" was announced


func _ready() -> void:
	Net.mark("scene read")
	process_mode = Node.PROCESS_MODE_ALWAYS
	# A fresh physics space per stage, so collision query order never depends on
	# what ran before. Machines with different histories still simulate alike.
	get_viewport().world_2d = World2D.new()
	Stacking.pvp_hook = func(a: Player, b: Player, pounding: bool) -> bool: return Pvp.head_landing(self, a, b, pounding)
	if Session.roster.is_empty():
		_fallback_roster()
	lockstep = Net.lockstep
	if lockstep != null:
		for e in Session.roster:
			_wire[int(e.slot)] = int(e.slot)
		input_provider = func(slot: int, t: int) -> Vector3: return lockstep.input_for(int(_wire.get(slot, slot)), t)
		Net.bot_reader = _think_for  # (the host's bots think here, and their presses go out like anyone's)
	_net_bots = NetBots.new(self)

	from_editor = not Session.editor_level.is_empty() and lockstep == null
	if from_editor:
		level = Level.from_dict(Session.editor_level)
	else:
		level_key = Session.play_path if Session.play_path != "" else Session.level_path()
		level = Level.load_file(level_key)
		if Session.race and Session.play_path == "" and not Session.from_map and level.minigame.is_empty():
			level.minigame = Session.race_rules()  # (Race mode: this campaign level, as a race to its goal)
	if not Session.from_map:  # (from the lobby: the Dark version by night, the Light by day - fixed for this run)
		Session.level_realm = "" if not Session.experimental() or from_editor or not level.minigame.is_empty() or level.width < 24 \
			else ("dark" if Session.is_night() else "light")
	Styles.set_level_style(level.play_style())  # (players, HUD and the rest drawn as the level is, not in 3D)
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	level.block_hit.connect(_on_block_hit)
	level.block_broken.connect(_on_block_broken)
	add_child(level)
	_art_backdrop = Art.build_backdrop(self, level.theme)
	if Session.settings.get("lighting", true):  # (the ambient bits go with the lighting effects: Low has neither)
		Atmosphere.build(self, level.theme)
	for r in level.rooms:
		_room_backdrop(r)
	_checkpoint_pos = level.spawn
	lives_on = Session.lives_enabled() and not from_editor and level.minigame.is_empty()
	var retrying: bool = lives_on and str(Session.retry.get("key", "")) == level_key
	if retrying:  # the whole team went down: back at the last checkpoint
		_checkpoint_pos = Vector2(float(Session.retry.x), float(Session.retry.y))
	Session.retry = {}

	_ents_node = Node2D.new()
	_ents_node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_ents_node)
	_actors = Node2D.new()
	_actors.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_actors)
	_fx = Node2D.new()
	_fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	_fx.z_index = 50
	Vfx.layer_2d = _fx
	add_child(_fx)

	for d in level.entity_defs:
		_create(d)
	for c in level.cells_with("o"):
		_create({"type": "coin", "x": c.x, "y": c.y})
	_place_realm_coins()
	_count_section_finds()
	_green_crown_waiting()
	_spawn_props()
	if retrying:
		for e in entities:
			if e.type == "checkpoint" and e.position.x <= _checkpoint_pos.x + 1.0:
				e.reached = true
				e.play("on")

	for entry in Session.roster:
		var p := Player.new()
		p.setup(entry.slot, entry.color)
		p.level = level
		p.world = self
		p.pad = _local_pad(entry)
		_actors.add_child(p)
		p.set_hat(int(entry.get("hat", -1)))
		p.team = int(entry.get("team", 0))
		p.bot_owners = int(entry.get("bot_owners", 0))
		p.bot_skill = int(entry.get("bot_skill", 5))
		p.bot_traits = int(entry.get("bot_traits", BotBrain.DEFAULT_TRAITS))
		p.bot_warp = int(entry.get("bot_warp", BotBrain.WARP_DEFAULT))
		p.bot_learn = str(entry.get("bot_learn", ""))
		if not from_editor:
			p.set_trail(Session.trail_of(p.slot))
			p.set_costume(Session.costume_of(p.slot))
			PetGrowth.give_perk(p, p.slot, not level.minigame.is_empty())
		players.append(p)
		_devices[entry.slot] = entry.device
		_hub.prime(entry.device)
	players.sort_custom(func(a: Player, b: Player) -> bool: return a.slot < b.slot)
	# (a crowd stands closer, and further right if the left edge is near, so nobody starts in a wall)
	var gap := minf(44.0, 440.0 / float(maxi(players.size() / 2, 1)))
	var lean := maxf(float(players.size() / 2) * gap - (level.spawn.x - 2.0 * Level.TILE), 0.0) if players.size() > 8 else 0.0
	for i in players.size():
		var off := float((i + 1) / 2) * gap * (1.0 if i % 2 == 1 else -1.0) + lean
		if retrying:
			players[i].place(_free_spot(_checkpoint_pos + Vector2(off, -Tuning.FEET_Y - 4.0)), false)
		else:
			# Same as retry: never start inside a wall (Hot Potato's old spawn sat in the pillar).
			players[i].place(_free_spot(level.spawn + Vector2(off, -Tuning.FEET_Y - 2.0)), false)
	if Session.twist == "stack" and level.start_section == "":  # (Remix: they start as a stack)
		for i in range(1, players.size()):
			if i % Remix.TOWER != 0:
				Stacking.attach(players[i], players[i - 1], 0.0)
	if Session.hub_arrive != "" and not from_editor and not retrying:  # back from a hub's door: out of it
		var door := find_door(Session.hub_arrive)
		if door != null:
			for i in players.size():
				var off := float((i + 1) / 2) * minf(gap, 30.0) * (1.0 if i % 2 == 1 else -1.0)
				players[i].place(_free_spot(door.position + Vector2(off, -Tuning.FEET_Y - 2.0)), false)
			_checkpoint_pos = door.position
	Session.hub_arrive = ""
	if lives_on:
		coin_meter = Session.coin_meter
		var anyone := players.any(func(p: Player) -> bool: return Session.lives_of(p.slot) > 0)
		for p in players:
			p.use_lives = true
			p.lives = Session.lives_of(p.slot) if anyone else Tuning.START_LIVES
			if p.lives <= 0:
				p.sit_out()  # ran out earlier in this level: still sitting out
				_out_seen[p.slot] = true
	# power-ups picked up on the world map (item house, ? blocks); online the host
	# sent everyone its list with the round, so every machine hands out the same
	if not from_editor:
		for p in players:
			for kind in Session.map_powers.get(p.slot, []):
				p.give(str(kind))
			for kind in Session.queued(p.slot):
				p.give(str(kind))
		Session.next_powers.clear()

	if not from_editor:
		Achievements.reach("party", players.size())
		Achievements.reach("bots_party", players.filter(func(p: Player) -> bool: return p.is_a_bot()).size())
	followers = Followers.new(self)
	_actors.add_child(followers)
	add_child(SyncSound.new(self))
	_actors.add_child(PassHints.new(self))
	_actors.move_child(followers, 0)
	if not from_editor and level.minigame.is_empty():
		followers.bring_parade()
		digs = PetDigs.in_level(self, level_key)

	camera = StageCamera.new()
	camera.bounds = level.main_rect
	add_child(camera)
	_refresh_peers()
	cams = {_my_cam(): camera}
	if lockstep != null:
		for peer: int in _peer_by_slot.values():
			if not cams.has(peer):
				var c := StageCamera.new()  # (another machine's: simulated here, never drawn)
				c.name = "Camera_%d" % peer
				c.bounds = level.main_rect
				c.enabled = false
				add_child(c)
				c.view_cam.enabled = false
				cams[peer] = c
	camera.mine = _my_player_spots()
	Sfx.own_2d = camera.mine  # (they always hear their own steps)
	camera.show_view()
	for peer: int in _cam_order():
		var who := _players_of(peer)
		(cams[peer] as StageCamera).track(who if not who.is_empty() else players, 0.0, true)
	Lighting.build(self)  # presentation only (in a level's Dark or Light version too: Lighting.realm)
	add_child(OffscreenLens.new(self))  # presentation only: the stragglers' magnifying lenses
	if level.minigame.is_empty() and Session.experimental():  # (each player's circle of Light or Dark: not in a versus game)
		var soul_light := SoulLight.new(func() -> Array:
			var out: Array = []
			for p in players:
				if not p.out and not p.is_a_bot() and is_instance_valid(p):
					out.append([p.slot, p.get_global_transform_with_canvas() * Vector2(0, -40)])
					if not p.dead:
						SoulLight.explore(p.slot, Vector2i((p.position / 384.0).floor()))  # (somewhere new: brighter)
			return out)
		soul_light.realm = {"dark": -1.0, "light": 1.0}.get(Lighting.realm(), 0.0)  # (the level's version, all round)
		soul_light.theme_dark = float(Lighting.spec(level.theme).players) > 0.0
		add_child(soul_light)

	hud = Hud.new()
	_mini = MiniPause.new(self)
	add_child(hud)
	if Styles.models("players"):
		add_child(RigStage.new(self))  # the players as live 3D figures (presentation only)
	Session.setting_changed.connect(_on_setting_changed)
	if not level.minigame.is_empty() and level.start_section != "" and not section_source(level.start_section).is_empty() 			and MapGame.has_mode(str(level.minigame.get("mode", ""))):
		_start_minigame_3d()
		return
	if not level.minigame.is_empty():
		_start_minigame()
		return
	speedrun = Session.speedrun and not from_editor and not Session.from_map and Session.play_path == ""
	if speedrun:
		var ghost := GhostRunner.load_points(level_key)
		if not ghost.is_empty():
			add_child(GhostRunner.new(self, ghost))
		hud.flash("SPEEDRUN: the clock starts when you move.  Back restarts.", 2.4, null, Hud.GOOD)
	var label := "Playtest" if from_editor else (Session.level_label() if Session.LEVELS.has(level_key) or not Session.levels_override.is_empty() else ("Secret" if level_key == Session.SECRET_LEVEL else (Session.island_label(level_key) if Session.island_label(level_key) != "" else "Bonus")))
	_title_base = "%s  %s" % [label, level.title]
	if Lighting.realm() == "dark":
		_title_base += "  (in the Dark)"
		hud.flash("In the Dark: all of you carry a heavy heart.\n\"The light shines in the darkness, and the darkness can never extinguish it.\" - John 1:5", 3.5, null, Color(0.6, 0.45, 0.85))
	elif Lighting.realm() == "light":
		_title_base += "  (in the Light)"
	if Session.twist != "":
		_title_base += "  -  " + Remix.name_of(Session.twist)
		get_tree().create_timer(3.4).timeout.connect(_say_twist)  # (the level's card has gone by then)
	hud.set_title(_title_base)
	var saved_medals := 0 if from_editor else int(Session.stats.get(level_key, {}).get("medals", 0))  # (which ones: bits)
	hud.intro("Playtest" if from_editor else "World " + label, "" if from_editor else "Remix: " + Remix.name_of(Session.twist) if Session.twist != "" else Session.world_name(),
		level.title, saved_medals, rescue_total)
	_show_totals()
	Sfx.play(&"start")
	Music.play(level_track(), 1.0)
	Music.ambience(level.theme)
	if not level.sections.is_empty() or level.entity_defs.any(func(d: Dictionary) -> bool: return d.get("type") == "portal3d"):
		_section_scene = load(SECTION_SCENE)  # (read now, so going into 3D later is instant)
	if level.start_section != "" and not section_source(level.start_section).is_empty():
		for p in players:  # a level that starts in 3D: straight in (its exit pipes come out at the spawn)
			p.enter_pipe(p.position)
			p.warp = Player.Warp.INSIDE
		_open_section_key(level.start_section, "")
	Net.mark("stage built")
	if lockstep == null:
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	else:
		Net.desync_detected.connect(_on_desync)


## A party game's 3D version: the scores here, the rules in the 3D section it opens straight into (MapGame).
func _start_minigame_3d() -> void:
	minigame = Minigame.new(self, level.minigame)
	minigame3d = true
	Sfx.play(&"start")
	Music.play(level_track(), 1.0)
	Music.ambience(level.theme)
	_section_scene = load(SECTION_SCENE)
	for p in players:
		p.enter_pipe(p.position)
		p.warp = Player.Warp.INSIDE
	_open_section_key(level.start_section, "")
	if lockstep == null:
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	else:
		Net.desync_detected.connect(_on_desync)


func _start_minigame() -> void:
	minigame = Minigame.new(self, level.minigame)
	minigame.start()
	Stacking.bounce_hook = minigame.on_head_bounce
	hud.set_title("Minigame  " + minigame.title())
	hud.show_tally(false)
	hud.intro("Minigame", "", minigame.title(), -1, 0)
	hud.flash(minigame.rules(), 3.0)
	hud.set_time(minigame.clock())
	Sfx.play(&"start")
	Music.play(level_track(), 1.0)
	Music.ambience(level.theme)
	if lockstep == null:
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	else:
		Net.desync_detected.connect(_on_desync)


func _exit_tree() -> void:
	Styles.set_level_style("")  # (back to each part's own style: the islands, the lobby)
	BotTactics.flush()  # (what the bots learned this level, onto the disk)
	if not _section_saved.is_empty():  # (left for the lobby from inside a section: the map's state back)
		Session.map_taken = _section_saved.get("taken", {})
		Session.map_powers = _section_saved.get("map_powers", {})
		Session.next_powers = _section_saved.get("next_powers", {})
		_section_saved = {}
		Net.set_up_jumps(true)
	if Net.bot_reader == Callable(self, &"_think_for"):
		Net.bot_reader = Callable()
	Stacking.bounce_hook = Callable()
	Stacking.pvp_hook = Callable()
	if lockstep != null:
		PhysicsServer2D.set_active(not get_tree().paused)


func level_track() -> String:
	return level.music if level.music != "" else Music.for_theme(level.theme)


## Couch play (not minigames): a controller that isn't playing joins mid-level by pressing A / Start,
## dropping in over a teammate. Online it's this machine's controllers, and the host says when they land
## (on every machine on the same tick: Net.roster_event).
func _drop_ins() -> void:
	if (input_provider.is_valid() and lockstep == null) or minigame != null or players.size() >= Session.MAX_PLAYERS:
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
		if f.just(InputFrame.JUMP) or f.just(InputFrame.PAUSE) \
				or (d >= 0 and not Input.is_joy_known(d) and f.pressed != 0):
			if InputHub.is_echo(d):  # (a gaming keyboard's own "pad", pressed with a key)
				continue
			if lockstep != null:
				_joining[d] = true
				Net.roster_event({op = "join", device = d, name = Session.saved_name(d)})
				return
			drop_in(d)
			return


## Online: what a bot of the host's does next (Net.bot_reader), from how things are now.
func _think_for(device: int) -> Vector3:
	for p in players:
		if int(_devices.get(p.slot, -1)) == device:
			return BotBrain.think(p, self)
	return Vector3.ZERO


## A hat or a name changed from a pause menu (BotsPage).
func on_cosmetics_changed(slot: int) -> void:
	var p := _player(slot)
	if p != null:
		p.set_color(Session.color_index_of(slot))
		p.set_hat(Session.hat_of(slot))
		p.set_costume(Session.costume_of(slot))
		p.set_trail(Session.trail_of(slot))
		p.team = Session.team_of(slot)
		if not from_editor:
			PetGrowth.give_perk(p, slot, not level.minigame.is_empty())
		hud.reset_chips()


## Adds a player for `device` mid-level: first free colour, beamed down beside a teammate. Online:
## `peer` is the machine they play on and `wire` their slot in the lockstep (RosterEvents).
func drop_in(device: int, peer := -1, wire := -1) -> Player:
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
	var p := Player.new()
	p.setup(slot, color)
	p.level = level
	p.world = self
	p.pad = _local_pad(entry)
	_actors.add_child(p)
	players.append(p)
	_devices[slot] = device
	_idle_pads.erase(device)
	_hub.prime(device)
	if lives_on:
		p.use_lives = true
		p.lives = Tuning.START_LIVES
	var anchor := _respawn_anchor(p)
	# beamed down onto the ground beside a teammate (the beam needs a floor to land on)
	var side := 1.0 if slot % 2 == 0 else -1.0
	var at := _anchor_spot(anchor) + Vector2(side * 56.0, 0) if anchor != null else level.spawn + Vector2(0, -Tuning.FEET_Y - 2.0)
	p.place(_free_spot(at), true)
	hud.flash("%s joined!" % Session.tag_of(slot), 2.0, Hud.portrait(color, slot), Session.look_color(color))
	Vfx.sound(&"tp_join", p.position, p.color)
	Juice.beam(_fx, p.position + Vector2(0, Tuning.FEET_Y), Session.look_color(color))
	p.beam_in()  # pops in stretched tall, then springs back (presentation)
	return p


## Leaving mid-level: not in minigames (their scores go by slot), and never the last player.
func can_drop_out() -> bool:
	return minigame == null and players.size() > 1 and state != State.RESULTS


## That player leaves for good: they beam up and away, their sprouts go to the
## nearest teammate, and everyone after them moves up a slot (P3 becomes P2),
## with their controllers, lives and sprouts, like dropping out on the map.
func drop_out(slot: int) -> void:
	var p := _player(slot)
	if p == null or not can_drop_out():
		return
	_mini.close_all()  # (slots are about to move)
	if _own != null:
		_own.close_all()
	if lockstep != null:
		var gone := BotsPage._entry_in(slot)
		Net.roster_left(int(gone.get("peer", 1)), int(gone.get("device", -1)))
	if p.carrier != null:
		Stacking.detach(p, Vector2.ZERO)
	if p.carried != null:
		Stacking.detach(p.carried, Vector2.ZERO)
	if p.mount != "":
		p._drop_mount_home()
	if not p.dead:
		Juice.beam(_fx, p.position + Vector2(0, Tuning.FEET_Y), Session.look_color(p.color), true)
		Juice.ghost_out(_fx, p.sprite, Session.look_color(p.color))
	hud.flash("%s left - see you!" % Session.tag_of(slot), 2.0, Hud.portrait(p.color, p.slot), Session.look_color(p.color))
	Vfx.sound(&"tp_leave", p.position, p.color)
	players.erase(p)
	p.queue_free()
	var remap := Session.drop_from_roster(slot)
	for q in players:
		q.slot = remap[q.slot]
		q.bot_owners = Session.remap_owners(q.bot_owners, remap)
		q.bot_traits = BotBrain.moved_follow(q.bot_traits, remap)
	_pause_by = int(remap.get(_pause_by, _pause_by))
	followers.renumber(slot, remap)  # (their sprouts leave with them)
	for d: Dictionary in [_devices, _provided_prev, _out_seen, _wire]:
		var moved := {}
		for k in d:
			if remap.has(int(k)):
				moved[remap[int(k)]] = d[k]
		d.clear()
		d.merge(moved)
	for a: Array[int] in [_missing, _offline, _finish_order]:
		var kept: Array[int] = []
		for k in a:
			if remap.has(k):
				kept.append(remap[k])
		a.assign(kept)
	_menu_axis.clear()
	_menu_side.clear()
	hud.reset_chips()


## This machine's controller for a roster entry (online, other machines' players have none here).
func _local_pad(entry: Dictionary) -> int:
	if lockstep != null and int(entry.get("peer", -1)) != Net.my_peer():
		return -1
	return int(entry.device)


func _fallback_roster() -> void:
	# Launched the stage directly: keyboard is P1, every connected pad joins too (a phone with a pad: the pads
	# alone - it has no keyboard).
	if not (Session.phone_web() and not InputHub.pads().is_empty()):
		Session.roster.append({slot = 0, device = InputHub.KB_A, color = 0})
	for d in InputHub.pads():
		var n := Session.roster.size()
		if n < Session.MAX_PLAYERS:
			Session.roster.append({slot = n, device = d, color = n})


# ============================================================================
# Entities
# ============================================================================

## The level's decor you can play with (prop.gd): every decor picture whose theme gives it something
## to do becomes a prop over its tile (the tile still draws it until it's moved or broken).
func _spawn_props() -> void:
	if minigame != null:
		return
	for cy in level.height:
		for cx in level.width:
			var d := level._decor_for(cx, cy, level.ch_str(cx, cy))
			if d == "":
				continue
			var pic := int(d.trim_prefix("decor_"))
			var kind := preload("res://scripts/entities/prop.gd").kind_of(level.theme, pic)
			if kind != "":
				_create({"type": "prop", "x": cx, "y": cy, "pic": pic, "kind": kind})


## Grab with empty hands next to a carryable prop: lift it.
func _lift_prop(p: Player) -> void:
	var best: Entity = null
	var best_d := 60.0
	for e in entities:
		var liftable: bool = (e.alive and e.type == "prop" and e.state == 0 and (e.kind == "carry" or e.kind == "carry_break")) \
			or (e.type == "turtle" and e.has_method("can_lift") and bool(e.call("can_lift")))  # (a shell, too)
		if liftable:
			var d := p.position.distance_to(e.position)
			if d < best_d:
				best = e
				best_d = d
	if best != null:
		best.lift(p)
		p.grab_cd = Tuning.THROW_COOLDOWN


func _create(d: Dictionary) -> Entity:
	var e := Catalog.make(str(d.get("type", "")))
	if e == null:
		return null
	e.def = d
	e.world = self
	e.id = _next_id
	_next_id += 1
	if d.has("px"):
		e.position = Vector2(float(d.px), float(d.py))
	_ents_node.add_child(e)
	e.setup()
	Lighting.attach(e, level.theme)
	Vfx.ambient(e, e.type)  # (presentation: a twinkle on things worth getting)
	e.reset_physics_interpolation()
	_made += 1
	e.spins = e.has_method(&"is_spinning_shell")
	entities.append(e)
	_lists_n = -1  # (the bots' lists: built again)
	return e


## Spawn an entity mid-game (projectiles, minions, popped power-ups).
func spawn(type: String, pos: Vector2, props := {}) -> Entity:
	var d: Dictionary = props.duplicate()
	d["type"] = type
	d["px"] = pos.x
	d["py"] = pos.y
	var e := _create(d)
	if e != null:
		e.active = true
	return e


func channel(ch: int) -> bool:
	return _ch_now.has(ch)


func power_channel(ch: int) -> void:
	if ch > 0:
		_ch_next[ch] = true


# ============================================================================
# Twin Berry: copies of a player
# ============================================================================

## Copies of players (Player.twin_of), oldest first. Simulation: made on the same tick everywhere (a pickup's
## touch), driven by their player's input frames, gone at a hit, a pit, a squeeze or a while off the screen.
var twins: Array[Player] = []
var _twins_made := 0
## How a copy looks: a little see-through, with a cool sheen (the real you keeps the name tag).
const TWIN_TINT := Color(0.78, 0.95, 1.2, 0.68)


## The players and their copies: everything that stands on, touches or presses things.
var pulls := true  # does anyone draw coins to them (a Coin Magnet, a flying buddy)? Asked once a tick, for all the coins
var _made := 0  # entities made so far


func bodies() -> Array[Player]:
	if twins.is_empty():
		return players
	var out: Array[Player] = []
	out.append_array(players)
	out.append_array(twins)
	return out


func twins_of(p: Player) -> Array[Player]:
	var out: Array[Player] = []
	for t in twins:
		if t.twin_of == p:
			out.append(t)
	return out


## The Twin Berry: a copy of `p` pops out beside them (up to Tuning.MAX_TWINS each). Not in minigames.
func add_twin(p: Player) -> void:
	if minigame != null or p.dead or p.twin_of != null or not players.has(p):
		return
	var mine := twins_of(p)
	if mine.size() >= Tuning.MAX_TWINS:
		return
	var t := Player.new()
	t.setup(p.slot, p.color)
	_twins_made += 1
	t.twin_id = _twins_made
	t.name = "P%d_twin%d" % [p.slot + 1, t.twin_id]
	t.twin_of = p
	t.level = level
	t.world = self
	t.team = p.team
	t.modulate = TWIN_TINT
	_actors.add_child(t)
	t.set_hat(p.hat)
	if p.costume != "":
		t.set_costume(p.costume)
	var at := _twin_spot(p, mine.size() + 1)
	t.place(at, false)
	t.velocity = p.velocity
	t.facing = p.facing
	t.invuln = 0.6  # (a moment to get clear of whatever's beside you)
	t.powers.assign(p.powers)
	t.twin_seen = p.position
	twins.append(t)
	effect("sparkle", at + Vector2(0, -24))
	t.beam_in()


## Where copy number `n` of `p` stands: a row behind them (or ahead, if a wall's behind), each TWIN_GAP
## further out, never through a wall; on top of them if there's no room either way.
func _twin_spot(p: Player, n: int) -> Vector2:
	for k in range(n, 0, -1):  # (the full distance on either side first: shorter ones would stand on another copy)
		for side: float in [-float(p.facing), float(p.facing)]:
			var spot := p.position + Vector2(side * Tuning.TWIN_GAP * k, 0)
			var clear := true
			var step := 0.0
			while clear and step <= Tuning.TWIN_GAP * k:
				clear = not _rect_solid(_stand_rect(p.position + Vector2(side * step, 0)))
				step += 16.0
			if clear and not _rect_solid(_stand_rect(spot)):
				return spot
	return p.position


func _stand_rect(at: Vector2) -> Rect2:
	return Rect2(at.x - Tuning.BODY_W * 0.5, at.y + Tuning.FEET_Y - Tuning.BODY_H, Tuning.BODY_W, Tuning.BODY_H)


## `p` is going down: one of their copies (the oldest) takes their place instead, and pops. False: none left.
func twin_takes_over(p: Player) -> bool:
	for t in twins:
		if t.twin_of == p and not t.dead and not t.twin_away:
			var at := t.position
			var v := t.velocity
			var face := t.facing
			if p.carrier != null:
				Stacking.detach(p, Vector2.ZERO)
			if p.carried != null:
				Stacking.detach(p.carried, Vector2.ZERO)
			t.die(true)
			p.place(at, true)
			p.velocity = v
			p.facing = face
			effect("sparkle", at + Vector2(0, -24))
			Sfx.play(&"pop", at)
			for o in twins:
				o.twin_seen = at  # (not a teleport: the copies stay where they are)
			return true
	return false


## Each copy takes its player's input, power-ups and star, then ticks like them (World._tick).
func _tick_twins(dt: float) -> void:
	for t in twins:
		var o := t.twin_of
		if t.dead:
			continue
		if o.is_warping():  # tucked away until they come out of the pipe
			t.twin_away = true
			t.visible = false
			t.velocity = Vector2.ZERO
			continue
		if t.twin_away or o.position.distance_to(t.twin_seen) > TWIN_TELEPORT:
			t.twin_away = false  # out of the pipe, or moved somewhere else at once (a room, a respawn): along with them
			t.place(_twin_spot(o, twins_of(o).find(t) + 1), false)
			t.velocity = o.velocity
			t.visible = true
		t.twin_seen = o.position
		t.input = o.input
		if t.bonk_t > 0.0 or t.cheer_t > 0.0:
			t.input = InputFrame.empty()
		t.powers.assign(o.powers)
		t.star_t = o.star_t
		t.skills = o.skills  # (the same jumps and falls as the one it copies)
		t.tick(dt)


## (well past the edge: a wide screen shows more than the base view, and a copy there is plainly in sight)
const TWIN_MARGIN := 320.0
const TWIN_TELEPORT := 320.0  # a player's jump in one tick bigger than this: they were moved, not ran


## `p`'s copies as berries, to take along somewhere else (they turn into copies again there).
func _berries(p: Player) -> Array[String]:
	var out: Array[String] = []
	for t in twins_of(p):
		if not t.dead:
			out.append("twin")
	for i in int(_section_copies.get(p.slot, 0)):  # (the level ended in 3D: the ones from in there)
		out.append("twin")
	return out


var _section_copies := {}  # slot -> their copies as the section closed its books, and any berry not turned yet


## Copies that were hit, fell out, lost their player, or stayed off the screen: popped and gone.
func _update_twins(dt: float) -> void:
	if twins.is_empty():
		return
	var limit := level.bounds.end.y + Tuning.FALL_MARGIN
	var keep: Array[Player] = []
	for t in twins:
		var o := t.twin_of
		var gone := t.dead or not players.has(o) or o.dead or (not t.twin_away and t.position.y > limit)
		if not gone and not t.twin_away:
			if state != State.PLAYING or _view_rect(cam_of(o)).grow(TWIN_MARGIN).has_point(t.position):
				t.offscreen_t = 0.0
			else:
				t.offscreen_t += dt
				gone = t.offscreen_t >= Tuning.TWIN_OFFSCREEN
		if gone:
			_pop_twin(t)
		else:
			keep.append(t)
	twins = keep


func _pop_twin(t: Player) -> void:
	if t.visible and t.position.y < level.bounds.end.y:
		effect("poof", t.position + Vector2(0, -20))
		Sfx.play(&"pop", t.position, 1.2)
	t.queue_free()


## A body's key in the host's corrections: a player's slot, a copy's number past them.
func _corr_key(p: Player) -> int:
	return p.slot if p.twin_of == null else 100000 + p.twin_id


func alive_players() -> Array[Player]:
	var out: Array[Player] = []
	for p in players:
		if not p.dead:
			out.append(p)
	return out


# ============================================================================
# Simulation tick
# ============================================================================

func _physics_process(dt: float) -> void:
	if section != null:
		return  # (the section steps itself, on these same ticks)
	if lockstep != null and not _lockstep_ready():
		return
	_step(dt)


## Online: this stage has loaded and drawn (Loading, or at once headless): the host starts everyone together.
func report_loaded() -> bool:
	if lockstep == null or lockstep != Net.lockstep:
		return false  # (not this machine's running round: an old scene still on its way out)
	if not _reported:
		_reported = true
		Net.round_loaded()
	return true


var _reported := false


func _step(dt: float) -> void:
	tick_count += 1
	if lockstep != null:
		var corr := Net.correction_for(tick_count)
		if not corr.is_empty():
			_apply_correction(corr[0], corr[1])
		for ev: Dictionary in Net.events_at(tick_count):  # (drop-ins, bots: on every machine on this tick)
			RosterEvents.apply(self, ev)
			_net_bots.refresh()
	var t0 := Time.get_ticks_usec()
	_tick(dt)
	tick_usec = Time.get_ticks_usec() - t0
	if lockstep != null:
		_snap_bodies()
		if _trace():  # (debug: `--trace3d` / ?trace3d, every player and camera every tick, to find a desync's tick)
			for p in players:
				print("TR2 %d p%d %d %d %d %d %d" % [tick_count, p.slot, roundi(p.position.x * SNAP), roundi(p.position.y * SNAP),
					roundi(p.velocity.x * SNAP), roundi(p.velocity.y * SNAP), int(p.grounded)])
			for peer: int in _cam_order():
				var c: StageCamera = cams[peer]
				print("TR2 %d c%d %d %d %d %d" % [tick_count, _cam_order().find(peer), roundi(c.position.x * SNAP),
					roundi(c.position.y * SNAP), roundi(c.zoom.x * ZOOM_SNAP), _groups.get(peer, []).size()])
		if tick_count % Net.CORR_EVERY == 0:
			Net.correction_point(tick_count, _correction_values())
		lockstep.simulated(tick_count, state_values)


## Online: every moving body onto a 1/256-pixel grid after each tick. The physics engine can land a
## body touching two tiles one bit apart in the browser build and the download (it adds up the
## contacts in an order that depends on memory layout), and one bit grows into a desync. A body resting
## on a floor always sits at the same fraction of a pixel, so on the grid both builds agree again.
## (Far finer than anything you could see; local play doesn't need it and doesn't do it.)
## Speeds go on a grid too, one that makes each tick's step a whole number of position steps: then
## a body moving freely stays right on the position grid, and the one-bit wobble can never tip it
## over to the next point (only a body pushed out of a wall or a slope can land between them).
const SNAP := 256.0


static var _trace_on := -1


static func _trace() -> bool:
	if _trace_on < 0:
		_trace_on = int("--trace3d" in OS.get_cmdline_user_args())
		if OS.has_feature("web") and DisplayServer.get_name() != "headless":
			_trace_on = maxi(_trace_on, int(str(JavaScriptBridge.eval("location.search", true)).find("trace3d") >= 0))
	return _trace_on == 1


## Where every body is, on the 1/256 px grid (as whole steps), for the host's corrections (Net):
## each player's slot, position, speed and last ground; each moving thing's id, position and speed.
## (Tagged, because they're applied a few ticks later, when things may have come or gone since.)
func _correction_values() -> PackedInt32Array:
	var out := PackedInt32Array()
	var vs := SNAP / Net.TICK_HZ
	for p in bodies():
		out.append_array([_corr_key(p), roundi(p.position.x * SNAP), roundi(p.position.y * SNAP), roundi(p.velocity.x * vs),
			roundi(p.velocity.y * vs), roundi(p.last_ground.x * SNAP), roundi(p.last_ground.y * SNAP)])
	out.append(-1)  # (the end of the players)
	for e in entities:
		if e is CharacterBody2D:
			out.append_array([e.id, roundi(e.position.x * SNAP), roundi(e.position.y * SNAP), roundi(e.velocity.x * vs),
				roundi(e.velocity.y * vs)])
	out.append(-1)
	for peer: int in _cam_order():
		var c: StageCamera = cams[peer]
		out.append_array([roundi(c.position.x * SNAP), roundi(c.position.y * SNAP), roundi(c.zoom.x * ZOOM_SNAP)])
	return out


## A guest: the host's values for an earlier tick against its own for that tick. Each that's a step or
## two off moves by the difference now (the same difference is still there: the bodies moved alike
## since). More than that isn't a rounding wobble: left alone, so the desync check sees it.
## (A quarter of a pixel: a body pushed out of a ceiling's corner can land 18 steps apart on the two builds -
## a player hopping off a friend's head into a low ceiling, 1-2 - and the camera following it carries that on.)
const CORR_MAX_STEPS := 64
const ZOOM_SNAP := 65536.0


func _apply_correction(mine: PackedInt32Array, host: PackedInt32Array) -> void:
	if mine.size() != host.size():
		return  # (not even the same bodies: a real desync)
	var vs := SNAP / Net.TICK_HZ
	var by_slot := {}
	for p in bodies():
		by_slot[_corr_key(p)] = p
	var by_id := {}
	for e in entities:
		if e is CharacterBody2D:
			by_id[e.id] = e
	var k := 0
	while k < mine.size() and mine[k] != -1:  # players: [slot, 6 values]
		if k + 7 > mine.size() or host[k] != mine[k]:
			return
		var p: Player = by_slot.get(mine[k])
		var d := _corr_deltas(mine, host, k + 1, 6)
		k += 7
		if p == null or d.is_empty():
			continue  # (gone since, or nothing to fix)
		p.position += Vector2(d[0], d[1]) / SNAP
		p.velocity += Vector2(d[2], d[3]) / vs
		p.last_ground += Vector2(d[4], d[5]) / SNAP
	k += 1
	while k < mine.size() and mine[k] != -1:  # moving things: [id, 4 values]
		if k + 5 > mine.size() or host[k] != mine[k]:
			return
		var e: CharacterBody2D = by_id.get(mine[k])
		var d := _corr_deltas(mine, host, k + 1, 4)
		k += 5
		if e == null or d.is_empty():
			continue
		e.position += Vector2(d[0], d[1]) / SNAP
		e.velocity += Vector2(d[2], d[3]) / vs
	k += 1
	for peer: int in _cam_order():  # (the cameras: they feed the game, and their smoothing would carry a step on)
		if k + 3 > mine.size():
			return
		var c := _corr_deltas(mine, host, k, 3)
		k += 3
		if not c.is_empty():
			var cam: StageCamera = cams[peer]
			cam.position += Vector2(c[0], c[1]) / SNAP
			cam.zoom += Vector2.ONE * c[2] / ZOOM_SNAP


## host - mine for `n` values from `at`: [] if they're all equal, or if any is more than a rounding wobble.
func _corr_deltas(mine: PackedInt32Array, host: PackedInt32Array, at: int, n: int) -> Array:
	var out := []
	var any := false
	for i in n:
		var d := host[at + i] - mine[at + i]
		if absi(d) > CORR_MAX_STEPS:
			return []
		any = any or d != 0
		out.append(float(d))
	return out if any else []


func _snap_bodies() -> void:
	var vs := SNAP / Net.TICK_HZ  # (speed steps: 1/256 px a tick)
	# (a position set only when snapping moves it: setting one tells the physics engine and everything that follows
	# the body - a still body, most of them, already sits on the grid)
	for p in bodies():
		var at := (p.position * SNAP).round() / SNAP
		if at != p.position:
			p.position = at
		p.velocity = (p.velocity * vs).round() / vs
		p.last_ground = (p.last_ground * SNAP).round() / SNAP
	for e in entities:
		if e is CharacterBody2D:
			var eat := (e.position * SNAP).round() / SNAP
			if eat != e.position:
				e.position = eat
			e.velocity = (e.velocity * vs).round() / vs
	for c: StageCamera in cams.values():
		var cat := (c.position * SNAP).round() / SNAP
		if cat != c.position:
			c.position = cat
		c.zoom = (c.zoom * ZOOM_SNAP).round() / ZOOM_SNAP


## Online: send this machine's inputs, then say whether every slot's frame for
## the next tick is here. While waiting, the physics server is held as well, so
## moving platforms advance exactly once per simulated tick on every machine.
func _lockstep_ready() -> bool:
	lockstep.produce(tick_count)
	Net.pace(tick_count)  # (how fast the next ticks come: a few of everyone's frames kept in hand)
	if not lockstep.has_tick(tick_count + 1):
		Net.pump()  # (a frame may have come in since the network was last read)
	if not lockstep.has_tick(tick_count + 1):
		PhysicsServer2D.set_active(false)
		lockstep.stalled()
		_waiting += 1
		if _waiting % 30 == 0:
			hud.flash(Net.waiting_text(lockstep.waiting_on(tick_count + 1)), 0.6)
		return false
	lockstep.ran()
	_waiting = 0
	PhysicsServer2D.set_active(not get_tree().paused)
	return true


func _tick(dt: float) -> void:
	if laps_on:
		lap_start()
	InputHub.in_play = state == State.PLAYING and not get_tree().paused
	InputHub.in_map = false
	InputHub.menu_devices = _mini.devices()
	if _own == null:
		_own = OwnMenus.new(self)
	InputHub.menu_devices.merge(_own.devices())
	for p in players:
		var bot := BotBrain.is_bot(int(_devices.get(p.slot, 0)))
		if bot and lockstep == null:  # (online the host thinks for them, and their presses come like anyone's)
			var think := BotBrain.think(p, self)
			p.input = InputFrame.make(_provided_prev.get(p.slot, 0), think.x, think.y, int(think.z))
			_provided_prev[p.slot] = p.input.held
		elif input_provider.is_valid():
			var raw: Vector3 = input_provider.call(p.slot, tick_count)
			p.input = InputFrame.make(_provided_prev.get(p.slot, 0), raw.x, raw.y, int(raw.z))
			_provided_prev[p.slot] = p.input.held
		elif _missing.has(p.slot):
			p.input = InputFrame.empty()
		else:
			p.input = _hub.poll(_devices[p.slot])
		if bot:
			BotBrain.act(p, self)  # (a warp to you: on every machine on the same tick)
	if laps_on:
		_lap("input + bots")
	WheelInput.on = minigame == null  # (a minigame's gear is its own: no power-up wheel there)
	if state == State.PLAYING:
		for p in players:
			if p.input.swap >= WheelInput.DANCE_BASE:  # (the dance wheel's pick)
				p.start_dance(WheelInput.DANCES[mini(p.input.swap - WheelInput.DANCE_BASE, WheelInput.DANCES.size() - 1)])
			elif p.input.swap > 0:  # (the power-up wheel's)
				wheel_swap(p, p.input.swap - 1)
	PowerWheel.sync(self, _wheels)
	if state == State.PLAYING:
		_own.step()  # (each player's own house game or shop, and online their full inventory: they stand still, everyone else plays on; first, so its presses are its own)
	elif not _own.menus.is_empty() and state != State.PAUSED:
		_own.close_all()
	if state == State.PLAYING:
		_mini.tick(dt)  # (opens them, steers them, and stops the players who have one open - online too: nobody else stops)
	elif not _mini.menus.is_empty():
		_mini.close_all()
	if state == State.PLAYING and _mini.everyone_in_one():
		hud.update_chips(players, minigame, followers)  # (a colour or power picked in there still shows)
		return  # (offline, everyone's in a little menu: the level waits for them)
	if lockstep != null and _net_presence():
		return
	match state:
		State.PAUSED:
			_pause_menu_input()
			return
		State.RESULTS:
			_results_t -= dt
			var skip := _results_t < _results_skip and players.any(
				func(p: Player) -> bool: return p.input.just(InputFrame.JUMP) and not BotBrain.is_bot(int(_devices.get(p.slot, 0))))
			if _results_t <= 0.0 or skip:
				if open_podium(hud):
					_results_t = NightPodium.TIME
				else:
					_leave_results()
				return
			for p in players:
				p.input = InputFrame.empty()
		State.PLAYING:
			for p in players:
				if p.input.just(InputFrame.PAUSE):
					_pause(p.slot)
					return
				if speedrun and p.input.just(InputFrame.BACK):  # (online: the host moves everyone)
					_change_scene("res://scenes/world.tscn", false)  # speedrun: an instant restart
					return
			_drop_ins()
	if boss_intro > 0.0 and state == State.PLAYING:
		_tick_boss_intro(dt)
	camera.cine = boss_intro > 0.0  # (presentation: the zoom setting steps aside for the intro)

	_tick_hub_travel()
	if lives_on and state == State.PLAYING:
		_bubble_requests()
	_ch_now = _ch_next
	_ch_next = {}
	_update_activity()
	if boss_intro > 0.0 and _intro_boss != null and is_instance_valid(_intro_boss):
		_intro_boss.active = false  # frozen and harmless until the intro ends
	var n := entities.size()
	for i in _early:
		var e := entities[i]
		if e.alive and e.active and not _stunned(e, dt):
			e.t += dt
			e.tick(dt)
	if laps_on:
		_lap("entities (early)")

	StackSync.finish(_free_players(), _devices)
	for p in players:
		if p.bonk_t > 0.0 or p.cheer_t > 0.0:
			p.input = InputFrame.empty()  # reeling from a bonk, or holding up a crown: no control for a moment
		p.tick(dt)
	_tick_twins(dt)
	BotBrain.signals(self, dt)
	if laps_on:
		_lap("players tick")
	var free := _free_players()
	for p in free:
		var asks := StackSync.drive(p, _devices) if minigame == null and p.held_prop == null else 0
		if minigame != null or p.held_prop != null:
			p.stack_drive = false
			p.stack_hold = -1
		if p.stack_drive:
			if p.carried == null:
				p.carrier.facing = p.facing  # (the head you're on throws you where you look: the path and the lock show it)
			if asks != 0 and not p.dead:
				Stacking.drive_grab(p, asks, free, _devices)
			continue
		if not p.dead and p.input.just(InputFrame.GRAB):
			if minigame != null and minigame.on_grab(p):
				continue  # dodgeball: it was a ball
			if p.held_prop != null:  # holding a rock or a pot: Grab throws it
				p.held_prop.call("throw_from", p)
				p.grab_cd = Tuning.THROW_COOLDOWN
				continue
			var had := p.carried
			Stacking.on_grab(p, free)
			if had == null and p.carried != null and minigame == null:
				StackSync.grabbed(p.carried, p, _devices, Pvp.on(self) and not Pvp.allies(p, p.carried))
			if had == null and p.carried == null and p.mount == "" and p.carrier == null:
				_lift_prop(p)  # nobody to pick up: a rock or a pot, if one's at your feet
	StackSync.tick(free, tick_count)  # (who's in step on each stack: before anyone moves)
	for p in free:
		if p.carrier != null:
			p.step_carried(dt)
	for p in free:
		if p.carrier == null:
			p.step(dt)
	StackSync.after(free)
	for t in twins:
		if not t.dead and not t.twin_away:
			t.step(dt)
	if Session.rule("player_collision"):  # off: everyone passes through everyone
		Stacking.resolve_contacts(free)
	Stacking.catches(free)
	for p in players:  # (a friend carried along: a kindness)
		if p.carried != null and p.carrier == null and not p.dead and p.carried.twin_of == null:
			Goals.carrying(p.slot, p.carried.slot, absf(p.velocity.x) > 60.0, tick_count)
	Goals.say(hud)
	PetGrowth.say(hud, followers)
	Stacking.sync(free)
	level.tick_crumble(dt, bodies())
	_update_warp(dt)
	if laps_on:
		_lap("players move + stacking")

	pulls = players.any(func(p: Player) -> bool: return p.pet_pull > 0 or p.powers.has("magnet"))
	for i in _awake:
		var e := entities[i]
		if e.alive and not e.early and e.active and not _stunned(e, dt):
			e.t += dt
			e.tick(dt)
	if laps_on:
		_lap("entities")
	_interact()
	if laps_on:
		_lap("interact")
	for t in twins:  # (a copy's stomp chain earns its player the 1-up)
		t.twin_of.pending_1up += t.pending_1up
		t.pending_1up = 0
	for p in players:
		while p.pending_1up > 0:
			p.pending_1up -= 1
			if lives_on:
				one_up(p, p.position + Vector2(0, -80))
	if digs != null and state == State.PLAYING:
		digs.tick(dt)
	_update_goal(dt)
	_update_deaths(dt)
	_update_twins(dt)
	_remove_dead_entities()
	if minigame != null and state == State.PLAYING and minigame.tick(dt):
		_show_minigame_results()

	if laps_on:
		_lap("goal, deaths, minigame")
	var focus := _boss_focus()
	camera.mine = _my_player_spots()
	Sfx.own_2d = camera.mine  # (they always hear their own steps)
	_refresh_peers()
	for peer: int in _cam_order():
		var c: StageCamera = cams[peer]
		c.focus = focus
		var g := _tracked_players(peer)
		_groups[peer] = g
		c.track(g, dt, false)
	_group = _groups.get(_my_cam(), [])
	_hold_in_view()
	_update_offscreen(dt)
	if laps_on:
		_lap("cameras")

	if state == State.PLAYING:
		if speedrun and not _run_started:
			_run_started = players.any(func(p: Player) -> bool: return p.input.held != 0 or p.input.move_x != 0.0)
		if not speedrun or _run_started:
			elapsed += dt
			if minigame == null:
				Session.day_tick(dt)  # (the day goes by in a level too)
				_deeds_tick(dt)
			if speedrun and tick_count % GhostRunner.RATE == 0 and not players.is_empty():
				_ghost_rec.append(players[0].position)
	hud.set_time(minigame.clock() if minigame != null else elapsed)
	if players.size() <= 4 or Engine.get_physics_frames() % 3 == 0:  # (a crowd: the cards every third tick - text built each time)
		hud.update_chips(players, minigame, followers)


## A setting changed mid-level: Models swaps the 3D figures in or out, Art redraws the level, its backdrop,
## the players and every sprite in the other style - there and then (presentation only).
func _on_setting_changed(key: String) -> void:
	if section != null:
		if not _section_settings.has(key):
			_section_settings.append(key)  # (this level's turn comes when the section hands back)
		return
	if key.ends_with("_style") and key != "art_style":  # (one part's style: its sprites redrawn, the players' figures)
		Art.forget_frames()
		for p in players:
			p.set_color(p.color)
			p.set_hat(Session.hat_of(p.slot))
		Art.refresh_tree(self)
		if key == "players_style" or key == "hats_style":
			_on_setting_changed("models")
		if hud != null:
			hud.reset_chips()
		return
	match key:
		"models":
			var stage: RigStage = null
			for c in get_children():
				if c is RigStage and not c.is_queued_for_deletion():
					stage = c
			if Styles.models("players") and stage == null:
				add_child(RigStage.new(self))
			elif not Styles.models("players") and stage != null:
				stage.fall_back(true)
		"art_style":
			level._rebuild()
			for n in _art_backdrop:
				if is_instance_valid(n):
					n.queue_free()
			_art_backdrop = Art.build_backdrop(self, level.theme)
			for p in players:
				p.set_color(p.color)
			Art.refresh_tree(self)
			for c in get_children():
				if c is RigStage and not c.is_queued_for_deletion():  # (the figures' outlines follow the style)
					c.fall_back(true)
					add_child(RigStage.new(self))


## Bonus rooms get a dim, cozy wall in place of the outdoor sky.
func _room_backdrop(r: Rect2) -> void:
	var sky: Array = Art.theme_info(level.theme).get("sky", ["#5aa0f0", "#cfe8ff"])
	var top := Color(sky[0]).darkened(0.78)
	var bottom := Color(sky[1]).darkened(0.62)
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	poly.vertex_colors = PackedColorArray([top, top, bottom, bottom])
	poly.z_index = -2
	add_child(poly)


## Players not inside a warp pipe right now.
func _free_players() -> Array[Player]:
	var out: Array[Player] = []
	for p in players:
		if not p.is_warping():
			out.append(p)
	return out


var _awake: PackedInt32Array = []  # the entities that could do anything this tick (awake, or in a bubble that may pop), in order...
var _early: PackedInt32Array = []  # ...those of them that go before the players...
var _shells: PackedInt32Array = []  # ...and everything that can be a spinning shell, awake or not
var _awake_n := 0                  # how many entities there were then (any after: new this tick)


func _update_activity() -> void:
	var xs: Array[float] = []  # (as at zoom 1, so the closer camera doesn't wake things later; online, every machine's)
	for peer: int in _cam_order():
		xs.append((cams[peer] as StageCamera).activity_x())
	_awake.clear()
	_early.clear()
	_shells.clear()
	_awake_n = entities.size()
	var one := xs[0] if xs.size() == 1 else INF
	for i in _awake_n:
		var e := entities[i]
		if e.spins:
			_shells.append(i)
		if e.trapped:
			e.active = false  # inside a Bubble Blaster bubble: frozen and harmless
		elif e.always_active:
			e.active = true
		else:
			var d := INF
			if one != INF:
				d = absf(e.position.x - one)
			else:
				for cx in xs:
					d = minf(d, absf(e.position.x - cx))
			if d < ACTIVE_RANGE:
				e.active = true
			elif d > SLEEP_RANGE:
				e.active = false
			if not e.active:
				continue
		_awake.append(i)
		if e.early:
			_early.append(i)


## Players touching entities, spin attacks, sliding shells, spikes and liquid.
## Each entity's hit box at the start of _interact, grown by INTERACT_SLACK: a quick "nowhere near" before the
## real (live) test, so each player doesn't ask every entity in the level for its box every tick. Anything
## that comes or moves more than the slack during it is still tested live.
const INTERACT_SLACK := 64.0
var _near_rects: Array[Rect2] = []
## Those boxes by column (BUCKET px wide): each player looks only at the entities in the columns its body is in,
## in the same order as before (lowest index first) - one in no column of theirs fails the box test anyway. One
## wider than WIDE columns (a room, an arena) is in `_wide`, looked at by everyone.
const BUCKET := 256.0
const WIDE := 24
var _buckets := {}  # column -> Array of entity indices, ascending
var _wide: Array = []


func _interact() -> void:
	var n := entities.size()
	_near_rects.resize(n)
	_buckets.clear()
	_wide.clear()
	var all := _awake.duplicate()  # (the ones asleep can't be touched: no need to ask where they are)
	for i in range(_awake_n, n):
		all.append(i)
	for i in all:
		var nr := entities[i].hit_rect().grow(INTERACT_SLACK)
		_near_rects[i] = nr
		var c0 := floori(nr.position.x / BUCKET)
		var c1 := floori(nr.end.x / BUCKET)
		if c1 - c0 > WIDE:
			_wide.append(i)
			continue
		for c in range(c0, c1 + 1):
			if not _buckets.has(c):
				_buckets[c] = []
			(_buckets[c] as Array).append(i)
	for p in bodies():  # (copies too: they stomp, collect and get hurt)
		if p.pound_landed:
			p.pound_landed = false
			_pound_shock(p)
			_sync_pound(p)
		if p.dead or p.is_warping():
			continue
		var pr := p.body_rect()
		if p.mount != "turtle" and p.paddle_t <= 0.0 and level.touches(Rect2(p.position.x - 6.0, p.position.y - 6.0, 12.0, 12.0), "~"):
			p.die(false)  # (a turtle swims; knocked off one, you tread water a while)
			continue
		if p.mount != "camel" and level.touches(pr.grow(2.0), "^"):
			p.hurt()  # (a camel's tough feet walk on spikes)
		var near: Array = _wide.duplicate()  # (the entities in this body's columns, lowest index first, each once)
		for c in range(floori(pr.position.x / BUCKET), floori(pr.end.x / BUCKET) + 1):
			var b: Variant = _buckets.get(c)
			if b != null:
				near.append_array(b)
		near.sort()
		var k := 0
		var last := -1
		var i := -1
		var spawned := false  # (after the nearby ones: every one spawned by a touch, still met, as before)
		while true:
			if not spawned:
				if k < near.size():
					i = near[k]
					k += 1
					if i == last:
						continue
					last = i
				else:
					spawned = true
					i = n
			else:
				i += 1
			if i >= entities.size():
				break
			var e := entities[i]
			if e.alive and e.active and (i >= n or _near_rects[i].intersects(pr)) and pr.intersects(e.hit_rect()):
				e.touch(p)
				credit_kill(p, e)
				if p.dead:
					break
		if not p.dead and p.spin_t > Tuning.SPIN_TIME - SPIN_HIT_TIME:
			var cut := p.has_power("cutlass")  # a sword: further, and it beats anything a star would
			var r := SPIN_REACH * (Tuning.CUTLASS_REACH if cut else 1.0) * PetGrowth.more(p.skills, "whirl")
			var reach := Rect2(p.position.x - r, p.position.y - r - 20.0, r * 2.0, r * 2.0)
			for e in entities:
				if e.alive and e.active and reach.intersects(e.hit_rect()):
					if cut and e is Enemy:
						(e as Enemy).power_hit(p.position.x)  # (a boss: a chip)
					elif e is Enemy:
						(e as Enemy).spun = true  # (a spin attack: shoves and damage ticks, unless the spin_kills rule)
						e.hit("spin", p.position.x)
						(e as Enemy).spun = false
					else:
						e.hit("spin", p.position.x)
					credit_kill(p, e)
	Pvp.tick(self)
	for i in range(_awake_n, entities.size()):
		if entities[i].spins:
			_shells.append(i)
	for i in _shells:
		var e := entities[i]
		if e.alive and e.is_spinning_shell():
			var r := e.hit_rect()
			for o in entities:
				if o != e and o.alive and o.active and o is Enemy and not o.dying and r.intersects(o.hit_rect()):
					o.hit("shell", e.position.x)


func _remove_dead_entities() -> void:
	var any_dead := false
	for e in entities:
		if not e.alive:
			any_dead = true
			e.queue_free()
	if any_dead:
		entities = entities.filter(func(e: Entity) -> bool: return e.alive)
		_lists_n = -1


func _update_goal(dt: float) -> void:
	if state != State.PLAYING or minigame != null:
		return  # (a race's finish line is the minigame's business)
	for p in players:
		if not p.finished and not p.dead and not p.is_warping() and p.position.x >= goal_x - 10.0 \
				and room.size.x == 0.0:
			finish_player(p)
	for t in twins:  # any copy reaching the goal finishes its player
		if not t.twin_of.finished and not t.dead and not t.twin_away and t.position.x >= goal_x - 10.0 and room.size.x == 0.0:
			finish_player(t.twin_of)
	if _countdown > 0.0:
		_countdown -= dt
		hud.set_countdown(_countdown)
		var sec := ceili(_countdown)
		if sec <= 5 and sec != _last_beep:
			_last_beep = sec
			Sfx.play(&"beep")
		var waiting := false
		for p in players:
			if not p.finished and not p.dead:
				waiting = true
		if _countdown <= 0.0 or not waiting:
			_show_results()


func finish_player(p: Player) -> void:
	if p.twin_of != null:
		p = p.twin_of  # (a copy at a goal you touch: it's yours)
	if minigame != null and minigame.mode == "race" and state == State.PLAYING:
		minigame.race_finish(p)  # (a level whose goal you touch with GRAB: it's a finish line too)
		return
	if state != State.PLAYING or minigame != null or p.finished or p.dead:
		return
	p.finished = true
	_finish_order.append(p.slot)
	if _finish_order.size() == 1:
		if p.carried != null or p.carrier != null:
			stack_goal = true
			Achievements.add("stack_clears")
		_countdown = Tuning.GOAL_COUNTDOWN
		hud.flash("%s reached the goal!" % Session.tag_of(p.slot), 2.0, Hud.portrait(p.color, p.slot), Session.look_color(p.color))
		Sfx.play(&"goal")
		if p.is_a_bot() and not from_editor:
			Achievements.add("bot_firsts")
	else:
		Sfx.play(&"checkpoint", p.position, 1.25)


## Falling out kills. Without lives, dead players respawn once their timer runs
## out; with lives (NSMBW) they come back in a bubble a teammate has to pop, and
## the level restarts at the checkpoint (or it's game over) if everyone is down.
func _update_deaths(dt: float) -> void:
	var limit := level.bounds.end.y + Tuning.FALL_MARGIN
	for p in players:
		if p.dead:
			if p.out:
				if not _out_seen.has(p.slot):
					_out_seen[p.slot] = true
					hud.flash("%s is out of lives!" % Session.tag_of(p.slot), 2.0, Hud.portrait(p.color, p.slot), Hud.BAD)
				continue
			if p.bubble or p.dead_t > 0.0 or _warp_from != null:
				continue
			if not lives_on:
				if minigame == null or minigame.can_respawn(p):
					_respawn(p)
			elif _wipe_t <= 0.0 and not alive_players().is_empty():
				_bubble_up(p)
		elif p.position.y > limit and not p.is_warping():
			p.die(false)
	if lives_on:
		_update_bubbles(dt)
		_update_wipe(dt)


## LB / Q: hide in a bubble on purpose (NSMBW), to be carried along by the others. (In a 2D hub P1's LB is
## also fast travel when held: theirs bubbles on letting go of a short tap instead - _tick_hub_travel.)
func _bubble_requests() -> void:
	for p in players:
		var asked := p.input.just(InputFrame.PREV)
		if p.slot == Session.lead_slot() and _hub_travel_on():
			asked = _travel_tap
		if asked and not p.dead and not p.is_warping() and not p.finished:
			if players.any(func(o: Player) -> bool: return o != p and not o.dead):
				p.enter_bubble(p.position + Vector2(0, -24))
				_neglect_t[p.slot] = -1e9  # (in on purpose, to be carried: no one's neglecting them)
				Sfx.play(&"bubble", p.position)


## A knocked-out player with lives left floats back in where they went down
## (kept on screen).
func _bubble_up(p: Player) -> void:
	var at := _clamp_to_view(p.death_pos + Vector2(0, -40), 90.0, cam_of(p))
	p.enter_bubble(at)
	Sfx.play(&"bubble", at)


## What a camera shows (the base resolution, so it's the same on every machine): this machine's, or `cam`.
func _view_rect(cam: StageCamera = null) -> Rect2:
	var c := cam if cam != null else camera
	var half := c.view * 0.5 / c.zoom.x
	return Rect2(c.position - half, half * 2.0)


func _clamp_to_view(pos: Vector2, margin: float, cam: StageCamera = null) -> Vector2:
	var r := _view_rect(cam).grow(-margin)
	return Vector2(clampf(pos.x, r.position.x, r.end.x), clampf(pos.y, r.position.y, r.end.y))


## Bubbles drift toward the nearest player (the one inside can wiggle it) and
## pop when anyone in play touches them.
func _update_bubbles(dt: float) -> void:
	for p in players:
		if not p.bubble:
			continue
		var stick := Vector2(p.input.move_x, p.input.move_y)
		var push := minf(stick.length(), 1.0)
		if push > 0.25:  # flying it: turn toward the stick, speed up along the heading
			p.bubble_idle_t = 0.0
			p.bubble_heading = rotate_toward(p.bubble_heading, DetMath.angle(stick), Tuning.BUBBLE_TURN * push * dt)
			var want := DetMath.from_angle(p.bubble_heading) * Tuning.BUBBLE_FLY_SPEED * push
			p.velocity = p.velocity.move_toward(want, Tuning.BUBBLE_THRUST * dt)
		else:  # let go: it glides on, slowing, and its heading follows where it's going
			p.bubble_idle_t += dt
			p.velocity *= DetMath.exp(-Tuning.BUBBLE_GLIDE * dt)
			if p.velocity.length() > 20.0:
				p.bubble_heading = rotate_toward(p.bubble_heading, DetMath.angle(p.velocity), 2.0 * dt)
			var target := _bubble_target(p)
			if target != null and p.bubble_idle_t > Tuning.BUBBLE_IDLE_DRIFT * PetGrowth.less(p.skills, "comeback"):  # left alone a while: off to a friend
				var to := target.position + Vector2(0, -70) - p.position
				var d := to.length()
				var drift := to / d * minf(d * 1.6, Tuning.BUBBLE_SPEED) * PetGrowth.more(p.skills, "comeback") if d > 1.0 else Vector2.ZERO
				p.velocity = p.velocity.lerp(drift, Tuning.BUBBLE_STEER)
		p.velocity = p.velocity.limit_length(Tuning.BUBBLE_FLY_SPEED * 1.2)
		var moved := p.position + p.velocity * dt
		var kept := _clamp_to_view(moved, 60.0, cam_of(p))
		if kept.distance_squared_to(moved) > 1.0:  # the screen's edge: it bumps off, softly
			var n := (kept - moved).normalized()
			if p.velocity.dot(n) < -60.0:
				Sfx.play(&"bubble_bonk", kept, 0.9 + 0.2 * (p.slot % 3))
			p.velocity -= n * minf(p.velocity.dot(n), 0.0) * 1.6
		p.position = kept
		if p.bubble_t < Tuning.BUBBLE_MIN_TIME or _wipe_t > 0.0:
			continue
		var r := Tuning.BUBBLE_RADIUS
		var ball := Rect2(p.position + Vector2(-r, -18.0 - r), Vector2(r, r) * 2.0)
		for o in players:
			if not o.dead and not o.is_warping() and o.body_rect().intersects(ball):
				_pop_bubble(p, o)
				break


func _bubble_target(p: Player) -> Player:
	var best: Player = null
	var best_d := INF
	for o in players:
		if o == p or o.dead or o.is_warping():
			continue
		var d := o.position.distance_squared_to(p.position)
		if d < best_d:
			best = o
			best_d = d
	return best


func _pop_bubble(p: Player, by: Player = null) -> void:
	if by != null and by != p:
		faith_deed(by, true, "")  # (a friend rescued: a good deed)
		BotBonds.helped(p.slot, by.slot)
		if by.twin_of == null:
			Goals.kind("pop", by.slot, p.slot, tick_count)
	if by != null and by.is_a_bot() != p.is_a_bot():
		Achievements.add("bot_rescues" if by.is_a_bot() else "bots_rescued")
	var at := _free_spot(p.position)
	p.place(at, true)
	p.velocity = Vector2(0, Tuning.BUBBLE_POP_HOP)
	Sfx.play(&"pop", at)
	effect("poof", at + Vector2(0, -20))


## Everyone down at once: "Too bad!", then a retry from the checkpoint, or game
## over when nobody has a life left.
func _update_wipe(dt: float) -> void:
	if state != State.PLAYING:
		return
	if _wipe_t > 0.0:
		_wipe_t -= dt
		if _wipe_t <= 0.0:
			_after_wipe()
		return
	if _warp_from != null:
		return
	for p in players:
		if not p.dead:
			return
	_wipe_t = Tuning.WIPE_TIME
	Music.stop(0.2)
	Sfx.play(&"lose")
	hud.flash("Too bad!", Tuning.WIPE_TIME - 0.4, null, Hud.BAD)


func _after_wipe() -> void:
	if players.all(func(p: Player) -> bool: return p.out):
		_show_game_over()
		return
	Session.retry = {"key": level_key, "x": _checkpoint_pos.x, "y": _checkpoint_pos.y}
	_change_scene("res://scenes/world.tscn", false)


func _show_game_over(on: Hud = hud) -> void:
	state = State.RESULTS
	_game_over = true
	_results_t = Tuning.GAME_OVER_TIME
	_results_skip = _results_t - 1.0
	Music.stop(0.3)
	Sfx.play(&"game_over")
	on.show_clear({"title": "GAME OVER", "tone": "over", "sub": "Everyone is out of lives!", "hold": _results_t,
		"news": [{"icon": Hud.heart, "tint": Color(1.0, 0.36, 0.42), "text": "You'll wake in dark bubbles at the chapel - but the light is always greater." if _to_map() and Session.experimental()
			else "Lives are back to %d - your progress is kept." % Tuning.START_LIVES}],
		"verse": "\"Though I fall, I will rise again.\"  - Micah 7:8",
		"next": "Back to the map..." if _to_map() else "Back to the lobby..."})


## Lives (and the coin meter) go back to the Session when the stage ends. revive:
## players who ran out come back with full lives (a new level, the lobby) - but back to an island, they come back
## with none, in a dark bubble at its chapel till a player of Light gives them a life (MapBubbles.place_dark); a
## retry or restart of this level keeps them sitting out.
func _save_lives(revive: bool) -> void:
	if not lives_on:
		return
	Session.coin_meter = coin_meter
	if _game_over and not (_to_map() and Session.experimental()):
		Session.lives.clear()
		return
	for p in players:
		Session.lives[p.slot] = (0 if _to_map() and Session.experimental() else Tuning.START_LIVES) if revive and p.lives <= 0 else p.lives


## An extra life. Out players stay out (a 1-up can't bring them back mid-level).
func one_up(p: Player, at: Vector2) -> void:
	if p.twin_of != null:
		p = p.twin_of
	if p.out:
		return
	p.lives = mini(p.lives + 1, Tuning.MAX_LIVES)
	SoulLight.lift(p.slot, SoulLight.ONE_UP)
	Vfx.sound(&"one_up", at, p.color)
	float_text("1UP", at, Color(0.45, 1.0, 0.4))


## A heart picked up: an extra life, held up overhead a moment as a crown is, and a note of who found it.
func collect_heart(p: Player, at: Vector2) -> void:
	one_up(p, at)
	if not p.dead and not p.out:
		p.cheer_t = Player.CHEER_TIME
		CrownGet.start_heart_2d(self, p, at, Player.CHEER_TIME)
	var who := p.twin_of if p.twin_of != null else p
	hud.flash("%s found a Heart!  +1 life" % Session.tag_of(who.slot), 1.8, Art.icon("power_1up"), Hud.GOOD)


## Where this machine's own (alive) players are, for the camera zoom setting: not bots, not
## other machines' players online.
func _my_player_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in alive_players():
		for e in Session.roster:
			if int(e.get("slot", -1)) == p.slot and int(e.get("device", -1)) != BotBrain.DEVICE \
					and (lockstep == null or int(e.get("peer", -1)) == Net.my_peer()):
				out.append(p.position)
	return out


## Who a camera frames: `peer`'s players online (this machine's when it's -1), everyone in local play.
func _tracked_players(peer := -1) -> Array[Player]:
	var mine := players
	var cam := camera
	if lockstep != null:
		if peer < 0:
			peer = _my_cam()
		mine = _players_of(peer)
		cam = cams.get(peer, camera)
	var list := mine.filter(func(p: Player) -> bool: return not p.dead and not p.is_warping())
	# Bots never pull the camera away from a person: while anyone it frames is a human, it frames only them,
	# and a bot off on its own shows in a magnifier (OffscreenLens) instead.
	var people := list.filter(func(p: Player) -> bool: return not BotBrain.is_bot(int(_devices.get(p.slot, 0))))
	if not people.is_empty():
		list = people
	if list.is_empty() and not lives_on:
		return mine
	if _free_roam():
		return StageCamera.main_group(list, cam.view, cam.min_zoom())  # stragglers get a lens, not a zoomed-out view for everyone
	return list  # with lives, the camera holds still while everyone is down (or in bubbles)


## Online: which machine each player is on (bots: the host's), for their camera.
func _refresh_peers() -> void:
	_peer_by_slot.clear()
	if lockstep == null:
		return
	for e in Session.roster:
		_peer_by_slot[int(e.get("slot", -1))] = int(e.get("peer", 1))


## The key of this machine's own camera in `cams`.
func _my_cam() -> int:
	return Net.my_peer() if lockstep != null else 0


func _cam_order() -> Array:
	var out := cams.keys()
	out.sort()
	return out


## The camera that frames this player: their machine's (online), or the one camera.
func cam_of(p: Player) -> StageCamera:
	if lockstep == null:
		return camera
	return cams.get(int(_peer_by_slot.get(p.slot, 1)), camera)


func _players_of(peer: int) -> Array[Player]:
	var out: Array[Player] = []
	for p in players:
		if lockstep == null or int(_peer_by_slot.get(p.slot, 1)) == peer:
			out.append(p)
	return out


## Same machine (always, in local play).
func _same_screen(a: Player, b: Player) -> bool:
	return lockstep == null or int(_peer_by_slot.get(a.slot, 1)) == int(_peer_by_slot.get(b.slot, 1))


## Out in the level itself (no boss arena, bonus room or minigame): the group is framed and anyone off
## on their own gets a magnifying lens and OFFSCREEN_KO seconds to get back.
func _free_roam() -> bool:
	return arena_rect.size.x <= 0.0 and room.size.x <= 0.0 and minigame == null


const OFFSCREEN_GRACE := 10.0  # seconds off screen, away from the group, before the countdown starts...
const OFFSCREEN_KO := 10.0     # ...and the countdown's length: knocked out at OFFSCREEN_GRACE + this
const OFFSCREEN_MARGIN := 24.0  # (a player this far past the edge still counts as on screen)
var _group: Array[Player] = []  # who this machine's camera framed this tick (each camera's: _groups)


## Off the camera's view and not in the group: the countdown runs (and runs back down twice as fast once
## you're back). At OFFSCREEN_KO you're out, like falling in a pit. Simulation: same on every machine.
func _update_offscreen(dt: float) -> void:
	for p in players:
		var view := _view_rect(cam_of(p)).grow(OFFSCREEN_MARGIN)  # (their own screen's)
		var group: Array = _groups.get(int(_peer_by_slot.get(p.slot, 1)) if lockstep != null else 0, [])
		# The "offscreen_ko" rule (Offscreen Kill Tick): off, a magnifier only shows where you are; on, off the
		# screen in a level or a minigame runs the countdown (never in a boss arena or bonus room: they fit).
		var counts := bool(Session.rule("offscreen_ko")) and (_free_roam() or (minigame != null and arena_rect.size.x <= 0.0 \
			and room.size.x <= 0.0)) and state == State.PLAYING and not p.dead and not p.bubble and not p.finished \
			and not p.is_warping() and p.carrier == null and not group.has(p)
		if counts and not view.has_point(p.position):
			p.offscreen_t += dt
			if p.offscreen_t >= OFFSCREEN_GRACE + OFFSCREEN_KO:
				p.offscreen_t = 0.0
				Sfx.play(&"lens_break", p.position)
				effect("sparkle", p.position)
				p.die(true)
		else:
			p.offscreen_t = maxf(p.offscreen_t - dt * 2.0, 0.0)


## Keep players inside what the camera can show (NSMBW screen edges), and inside
## a boss arena while a fight is on.
func _hold_in_view() -> void:
	for p in bodies():
		if p.carrier != null or p.dead or p.is_warping():
			continue
		var area := cam_of(p).play_area()  # (their own screen's edges)
		if arena_rect.size.x > 0.0:
			area = Vector2(maxf(area.x, arena_rect.position.x + 24.0), minf(area.y, arena_rect.end.x - 24.0))
		if _free_roam():
			continue  # out in the level nobody's held in (that stopped runners mid-jump over a gap): the camera
			# follows the group, and anyone who strays too far gets the lens and its countdown instead
		if minigame != null and arena_rect.size.x <= 0.0 and BotBrain.is_bot(int(_devices.get(p.slot, 0))):
			continue  # (a minigame's camera follows the people: a bot goes where it likes, in a magnifier)
		var push := 0.0
		if p.position.x < area.x:
			push = area.x - p.position.x
			p.velocity.x = maxf(p.velocity.x, 0.0)
		elif p.position.x > area.y:
			push = area.y - p.position.x
			p.velocity.x = minf(p.velocity.x, 0.0)
		if push != 0.0:
			p.move_and_collide(Vector2(push, 0))
			if absf(p.position.x - clampf(p.position.x, area.x, area.y)) > 8.0:
				p.die(true)  # squeezed between the screen edge and a wall


func _respawn(p: Player) -> void:
	if arena_rect.size.x > 0.0:
		var ax := arena_rect.position.x + 2.0 * Level.TILE + (p.slot % 8) * 48.0
		p.place(Vector2(ax, arena_rect.position.y + 2.0 * Level.TILE), true)
	elif room.size.x > 0.0:
		p.place(_room_entry + Vector2(((p.slot % 6) - 2.5) * 40.0, -180.0), true)
	else:
		var anchor := _respawn_anchor(p)
		if anchor != null and absf(_checkpoint_pos.x - cam_of(p).position.x) > 900.0:
			# The group moved on: drop back in above a teammate instead of far behind.
			p.place(_anchor_spot(anchor) + Vector2(0, -260), true)
		else:
			var x := _checkpoint_pos.x + ((p.slot % 6) - 2.5) * 40.0
			p.place(Vector2(x, _checkpoint_pos.y - Tuning.FEET_Y - 4.0), true)
	p.place(_free_spot(p.position), true)
	Vfx.sound(&"respawn", p.position, p.color)
	effect("sparkle", p.position + Vector2(0, -20))
	if minigame != null:
		minigame.on_respawn(p)


## How many players are still in it (not sitting out of lives): what "needs 2 players" counts.
func playing_count() -> int:
	var n := 0
	for p in players:
		if not p.out:
			n += 1
	return maxi(n, 1)


## The entities the bots look through, by kind, in the entities' own order (so the same picks as going through
## them all): "enemy", "hazard" (what isn't an enemy but hurts: Entity.bot_hazard), "coin", "boss", "spring",
## "switch", "dodgeball", "goal", "find" (what's there to be found), "way" (pipes and portals). Built once when asked, again whenever an entity comes or goes - the bots'
## helpers each went through every entity, every bot, every tick.
var _lists: Dictionary = {}
var _lists_n := -1


func bot_list(kind: String) -> Array:
	if _lists_n != entities.size():
		_lists_n = entities.size()
		_lists = {"enemy": [], "hazard": [], "coin": [], "boss": [], "spring": [], "switch": [], "dodgeball": [], "goal": [], "mover": [], "falling": [],
			"jet": [], "find": [], "way": []}
		for e in entities:
			if e is Enemy:
				_lists.enemy.append(e)
			elif e.type in HAZARD_TYPES:
				_lists.hazard.append(e)
			match e.type:
				"coin", "loose_coin": _lists.coin.append(e)
				"spring": _lists.spring.append(e)
				"plate", "lever": _lists.switch.append(e)
				"dodgeball": _lists.dodgeball.append(e)
				"goal_interact": _lists.goal.append(e)
				"mover": _lists.mover.append(e)
				"falling": _lists.falling.append(e)
				"warp", "portal3d": _lists.way.append(e)
				"medal", "green_coin", "seed", "scroll", "golden_sprout", "captive", "heart": _lists.find.append(e)
			if e.type in JETS:
				_lists.jet.append(e)
			elif e.type.begins_with("boss_"):
				_lists.boss.append(e)
	return _lists[kind]


## Entities that aren't enemies but hurt (their scripts override Entity.bot_hazard).
const HAZARD_TYPES := ["saw", "firebar", "spike_trap"]
## ...and what throws whoever's standing there up in the air.
const JETS := ["spring", "geyser", "fan", "bumper"]


## Nearest spot to `pos` where a standing player's body overlaps no solid cell: close by first (a few tiles up,
## then alternating left / right), and only then further up - so a spot under a low ceiling isn't found on top
## of the rock above it.
func _free_spot(pos: Vector2) -> Vector2:
	for rise: Array in [[0, 4], [4, 10]]:
		for dx in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
			for dy in range(int(rise[0]), int(rise[1])):
				var at := pos + Vector2(dx * Level.TILE, -dy * Level.TILE)
				var body := Rect2(at.x - Tuning.BODY_W * 0.5, at.y + Tuning.FEET_Y - Tuning.BODY_H, Tuning.BODY_W, Tuning.BODY_H)
				if not _rect_solid(body):
					return at
	return pos


func _rect_solid(r: Rect2) -> bool:
	var c0 := Level.cell_of(r.position)
	var c1 := Level.cell_of(r.end - Vector2(0.01, 0.01))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			if level.is_solid_cell(Vector2i(cx, cy)) or "/\\-".contains(level.ch_str(cx, cy)):
				return true
	return false


## A teammate to drop back in above: online, one on the same screen first (their camera's there).
func _respawn_anchor(exclude: Player) -> Player:
	var best: Player = null
	var best_d := INF
	var cam := cam_of(exclude)
	for pass_no in 2:
		for p in players:
			if p == exclude or p.dead or p.carrier != null or p.is_warping() or p.out:
				continue
			if not p.grounded and p.last_ground == Vector2.ZERO:
				continue
			if pass_no == 0 and not _same_screen(p, exclude):
				continue
			# (one standing on the ground first; else one in the air, by the ground they last stood on)
			var d := absf(p.position.x - cam.position.x) + (0.0 if p.grounded else 100000.0)
			if d < best_d:
				best = p
				best_d = d
		if best != null or lockstep == null:
			break
	return best


## Where to come back by `anchor`: where they stand, or (in the air) the last ground they stood on.
func _anchor_spot(anchor: Player) -> Vector2:
	return anchor.position if anchor.grounded else anchor.last_ground


# ============================================================================
# Events entities report
# ============================================================================

## Group warps, NSMBW style: whoever crouches on a warp pipe goes in, the others
## get WARP_FOLLOW seconds to follow, then everyone left is pulled along so the
## shared camera never has to split. They all pop out of the destination pipe.
func enter_warp(p: Player, from: Entity, to: Entity) -> void:
	if p.twin_of != null:
		return  # (copies wait outside: they come out beside you)
	if state != State.PLAYING or p.is_warping() or p.carrier != null:
		return
	if _warp_from == null:
		_warp_from = from
		_warp_to = to
		_warp_t = WARP_FOLLOW
		if alive_players().size() > 1:
			hud.flash("%s went %s - follow!" % [Session.tag_of(p.slot), "through a portal" if _is_portal(from) else "down a pipe"],
				2.0, Hud.portrait(p.color, p.slot), Session.look_color(p.color))
	elif _warp_from != from:
		return
	var stack := _stack_of(p)  # (whoever's on their head comes along, still up there)
	if _is_portal(from):  # (2D <-> 3D: drawn into its middle, spinning away)
		for i in stack.size():
			stack[i].enter_portal(from.call("centre"), i, stack.size())
		Sfx.play(&"tp_join", from.position, 0.8)
		effect("sparkle", from.call("centre"))
	else:
		for i in stack.size():
			stack[i].enter_pipe(from.mouth(), i, stack.size())
		Sfx.play(&"pipe", from.position)


## `p` and everyone on their head, from the bottom up, settled on each other.
func _stack_of(p: Player) -> Array[Player]:
	var out: Array[Player] = [p]
	out.append_array(Stacking.tower_above(p))
	for q in out:
		q.climb_t = 0.0
		q.sync_roll = false
	return out


## Down held by `p`, or by whoever drives the stack on their head (StackSync.drive): into a pipe.
func holds_down(p: Player) -> bool:
	var who = StackSync.driver(p)
	return p.holding_down() or (who != null and who.holding_down())


## ...and Up just pushed, standing: into a portal.
func holds_up(p: Player) -> bool:
	var who = StackSync.driver(p)
	return p.up_pushed() or (who != null and p.grounded and who.up_pushed())


## A portal (2D <-> 3D) rather than a pipe: the swirling ring kind of portal3d.
func _is_portal(e: Entity) -> bool:
	return e != null and e.type == "portal3d" and not bool(e.call("pipe_look"))


## Someone crouched on a 3D pipe or stepped into a portal: the group follows them in, as down a warp
## pipe (enter_warp), and once they're all in, the section opens (_open_section).
func enter_section(p: Player, portal: Entity) -> void:
	if p.twin_of != null:
		return
	if section != null or (_warp_to != null and _warp_to != portal):
		return
	if section_source(str(portal.prop("section", ""))).is_empty():
		if _warp_from == null and tick_count % 90 == 0:
			hud.flash("This portal's 3D section isn't made yet (the level editor: New 3D section)", 1.5)
		return
	enter_warp(p, portal, portal)


## Where a 3D section comes from: this level's own (saved inside its file, by id), or an older map file
## a portal names by its path. {} when there's none.
func section_source(key: String) -> Dictionary:
	if key == "":
		return {}
	if level.sections.has(key) and level.sections[key] is Dictionary:
		return {"dict": level.sections[key], "path": "%s#%s" % [level_key if level_key != "" else "playtest", key]}
	if key.ends_with(".json") and Content.exists(key):
		return {"file": key, "path": key}
	return {}


func find_portal(id: String) -> Entity:
	for e in entities:
		if e.type == "portal3d" and str(e.prop("id", "")) == id:
			return e
	return null


## Everyone's in: hold this level still and start the section (on the same tick on every machine, so
## online it's simply more of this round).
func _open_section(portal: Entity) -> void:
	_open_section_key(str(portal.prop("section", "")), str(portal.prop("id", "")))


## A section by its key (a portal's, or the level's start_section with no portal: `from` "").
func _open_section_key(key: String, from: String) -> void:
	var src := section_source(key)
	if src.is_empty():
		return
	_section_from = from
	_section_t0 = tick_count
	_section_hold.clear()
	_section_env.clear()
	for c in get_children():
		if c is WorldEnvironment:
			_section_env.append(c)
			remove_child(c)
			continue
		var vis: Variant = null
		if c is CanvasItem or c is CanvasLayer:
			vis = c.visible
			c.visible = false
		_section_hold.append([c, c.process_mode, vis])
		c.process_mode = Node.PROCESS_MODE_DISABLED
	# The section borrows the map's state: its own taken coins (this level's, kept between visits) and
	# everyone's power-ups as they are now.
	_section_saved = {"taken": Session.map_taken, "map_powers": Session.map_powers, "next_powers": Session.next_powers}
	Session.map_taken = _section_taken
	var powers := {}
	for p in players:
		powers[p.slot] = Array(p.powers.duplicate()) + _berries(p)
	for t in twins:  # (the copies go in with them: MapTwins)
		t.queue_free()
	twins.clear()
	Session.map_powers = powers
	Session.next_powers = {}
	_section_ops.clear()
	_section_roster = Session.roster.duplicate(true)
	_section_settings.clear()
	if _section_scene == null:
		_section_scene = load(SECTION_SCENE)
	var m: Node = _section_scene.instantiate()
	var info := {"world": self, "path": str(src.path), "tick": tick_count, "wire": _wire.duplicate(), "from": _section_from,
		"stacks": StackSync.chains(players)}  # (still stacked in there)
	if src.has("dict"):
		info["dict"] = src.dict
	m.set("section", info)
	Styles.set_level_style("")  # (a 3D section: each part in its own style, 3D models and all)
	section = m
	add_child(m)
	Sfx.play(&"tp_join" if _section_from != "" else &"pipe")


## The section says what it did to the roster (a drop-in, a drop-out), to do the same here afterwards.
func section_op(op: Array) -> void:
	_section_ops.append(op)


## The level's clock ran on in the section, and what they picked up or spent in there, and whoever dropped in or out,
## is the level's too.
func _section_books() -> void:
	if state == State.PLAYING:
		elapsed += float(maxi(int(section.get("tick")) - _section_t0, 0)) / float(Net.TICK_HZ)
	_section_t0 = int(section.get("tick"))
	var after := {}
	for p in players:
		after[p.slot] = Session.map_powers_for(p.slot)
	_section_taken = Session.map_taken
	Session.map_taken = _section_saved.get("taken", {})
	Session.map_powers = _section_saved.get("map_powers", {})
	Session.next_powers = _section_saved.get("next_powers", {})
	_section_saved = {}
	# (in the same order; the roster as it ends keeps what the section set on it: names, bots)
	if not _section_ops.is_empty():
		var final := Session.roster.duplicate(true)
		Session.roster.assign(_section_roster)
		for op: Array in _section_ops:
			if op[0] == "in":
				drop_in(int(op[1]), int(op[2]), int(op[3]))
			elif op[0] == "out":
				drop_out(int(op[1]))
		if final.size() == Session.roster.size():
			Session.roster.assign(final)
		for p in players:
			on_cosmetics_changed(p.slot)
	for p in players:
		BotsPage.dress(p)  # (bots changed in there: so they are here)
	_section_ops.clear()
	_section_roster.clear()
	for p in players:
		var mt: MapTwins = section.get("twins")
		_section_copies[p.slot] = (mt.count(p.slot) if mt != null else 0) + (after.get(p.slot, []) as Array).count("twin")
		var kept: Array[String] = []
		for k: Variant in after.get(p.slot, p.powers):
			if str(k) not in ["", "star", "twin"] and not kept.has(str(k)):
				kept.append(str(k))
		p.powers.assign(kept.slice(maxi(kept.size() - Tuning.MAX_POWERS, 0)))
		if lives_on and p.lives <= 0 and not p.out:
			p.sit_out()  # (ran out of lives in there: sitting out here too)


## The level ends in its 3D section (on the same tick everywhere), and its results come up right there, over it
## (WorldMap.level_over): `goal_slot` touched the goal flag, and everyone's cleared it; -1: nobody has a life left.
func end_in_section(goal_slot: int) -> void:
	_section_books()
	var on: Hud = section.get("hud")
	if goal_slot < 0:
		_show_game_over(on)
		return
	var order: Array = [_player(goal_slot)] + Array(players)
	for p: Player in order:
		if p != null and not p.finished and not p.out:
			p.finished = true
			_finish_order.append(p.slot)
	if not _finish_order.is_empty() and _player(_finish_order[0]).is_a_bot() and not from_editor:
		Achievements.add("bot_firsts")
	_show_results(on)


## Out of the section by its portal or pipe (on the same tick everywhere): back to this level at `exit_id`'s portal
## (else the one they went in by).
func end_section(exit_id: String) -> void:
	var m := section
	if m == null:
		return
	_section_books()
	var stacks := StackSync.chains(m.get("players"))  # (as they're stacked now, not as they went in)
	for p in players:
		p.carrier = null
		p.carried = null
	StackSync.relink(players.filter(func(p: Player) -> bool: return not p.dead), stacks,
		func(r: Player, base: Player) -> void: Stacking.attach(r, base, 0.0))
	tick_count = int(m.get("tick"))
	section = null
	remove_child(m)
	m.queue_free()
	for row: Array in _section_hold:
		var c: Node = row[0]
		if not is_instance_valid(c):
			continue
		c.process_mode = row[1]
		if row[2] != null:
			c.visible = row[2]
	_section_hold.clear()
	Styles.set_level_style(level.play_style())  # (back in the side-on level: its own style again)
	for env: Node in _section_env:
		add_child(env)
	_section_env.clear()
	Vfx.layer_2d = _fx
	Vfx.layer_3d = null
	Net.set_up_jumps(true)
	if lockstep != null:
		lockstep.read_yaw = Callable()
		Net.bot_reader = _think_for
	Stacking.pvp_hook = func(a: Player, b: Player, pounding: bool) -> bool: return Pvp.head_landing(self, a, b, pounding)
	if minigame != null:
		Stacking.bounce_hook = minigame.on_head_bounce
	camera.make_current()
	Music.play(level_track(), 0.6)
	Music.ambience(level.theme)
	for key: String in _section_settings:
		_on_setting_changed(key)
	_section_settings.clear()
	var out := find_portal(exit_id)
	if out == null:
		out = find_portal(_section_from)
	var mouth: Vector2 = out.mouth() if out != null else level.spawn
	for p in players:
		if not p.dead and p.warp == Player.Warp.NONE:
			p.enter_pipe(mouth)  # (dropped in meanwhile: they come out with everyone)
			p.warp = Player.Warp.INSIDE
	_come_out(mouth, 1.0 / Net.TICK_HZ, out if _is_portal(out) else null)
	for p in players:
		for i in int(_section_copies.get(p.slot, 0)):
			add_twin(p)
	_section_copies.clear()


func find_warp(id: String) -> Entity:
	for e in entities:
		if e.type == "warp" and str(e.prop("id", "")) == id:
			return e
	return null


func _update_warp(dt: float) -> void:
	for p in players:
		if p.is_warping():
			p.warp_step(dt)
	if _warp_from == null:
		return
	_warp_t -= dt
	var all_in := true
	for p in players:
		if not p.dead and p.warp != Player.Warp.INSIDE:
			all_in = false
	if not all_in and _warp_t > 0.0:
		return
	if _warp_to.type == "portal3d":
		var portal := _warp_to
		_warp_from = null
		_warp_to = null
		_open_section(portal)
		return
	_come_out(_warp_to.mouth(), dt)


## The group pops out of the pipe (or portal) at `mouth`, the camera on them.
func _come_out(mouth: Vector2, dt: float, portal: Entity = null) -> void:
	room = level.room_at(mouth + Vector2(0, -8))
	for c: StageCamera in cams.values():
		c.bounds = room if room.size.x > 0.0 else level.main_rect
	_room_entry = mouth
	# (each stack comes out as one, as tall as there's room for; whoever's left over comes out after, on their own)
	var out: Array = []
	var over: Array = []
	var from := (portal.call("centre") as Vector2) + Vector2(0, Tuning.FEET_Y) if portal != null else mouth
	for p in players:
		if p.dead or p.carrier != null:
			continue
		var stack := _stack_of(p)
		var room_for := _stack_room(from, stack.size())
		for r: Player in stack.slice(room_for):
			Stacking.detach(r, Vector2.ZERO)
			over.append([r])
		out.append(stack.slice(0, room_for))
	out.append_array(over)
	var k := 0
	var wait := 0.0
	for stack: Array in out:
		var side := 1.0 if k % 2 == 0 else -1.0
		for i in stack.size():
			if portal != null:  # (spun out of the portal's middle, one after another)
				(stack[i] as Player).leave_portal(portal.call("centre"), wait, side * (110.0 + (k / 2) * 40.0), i, stack.size())
			else:
				(stack[i] as Player).leave_pipe(mouth, wait, side * (140.0 + (k / 2) * 45.0), i, stack.size())
		wait += (0.14 if portal != null else 0.18) + Player.warp_extra(stack.size())
		k += 1
	for p in players:
		if p.bubble:  # bubbles come along
			p.position = mouth + Vector2(0, -200)
			p.velocity = Vector2.ZERO
			p.reset_physics_interpolation()
	_warp_from = null
	_warp_to = null
	for peer: int in _cam_order():
		var who := _players_of(peer)
		(cams[peer] as StageCamera).track(who if not who.is_empty() else players, dt, true)
	if portal != null:
		Sfx.play(&"tp_join", mouth, 0.9)
		effect("sparkle", portal.call("centre"))
	else:
		Sfx.play(&"pipe", mouth)


## How many of a stack of `n` there's room for, stood with its feet at `feet`: one at least.
func _stack_room(feet: Vector2, n: int) -> int:
	var fit := 1
	while fit < n:
		var at := feet + Tuning.HEAD_OFFSET * fit
		if _rect_solid(Rect2(at.x - Tuning.BODY_W * 0.5, at.y - Tuning.BODY_H, Tuning.BODY_W, Tuning.BODY_H)):
			break
		fit += 1
	return fit


## A block bumped: what's on top gets knocked, a coin brick pays, a ? block's
## item comes out the way the hit pushed (block.out): up from below, down from a
## ground pound above (falling), out the far side from a side hit (sliding off).
func _on_block_hit(block: Level.Block, by: Player) -> void:
	if block.out == Vector2.UP:
		var above := Rect2(block.position.x - 30.0, block.position.y - 32.0 - 24.0, 60.0, 30.0)
		for e in entities:
			if e.alive and e.active and above.intersects(e.hit_rect()):
				if e.type == "coin":
					if by != null:
						e.touch(by)
				else:
					e.hit("bump", block.position.x)
	if block.kind == "C" and block.paid:
		add_coins(1, block.position + block.out * 56.0, by)
	if block.question and not _popped_cells.has(block.cell):
		_popped_cells[block.cell] = true
		# hidden blocks hold extra lives (NSMBW); the rest cycle through the power-ups
		var cycle: Array = THEME_POWERS.get(level.theme, KIND_CYCLE)
		var held := str(level.block_items.get(block.cell, ""))  # (one the level's maker filled: always that)
		if held == "1up" and not lives_on:
			held = ""  # (no lives to give)
		var kind := held if held != "" else ("1up" if block.found and lives_on else str(cycle[_popped % cycle.size()]))
		if held == "" and kind != "1up":
			_popped += 1
		if block.out == Vector2.UP:
			spawn("powerup", block.position + Vector2(0, -32), {"kind": kind, "from_block": true})
		elif block.out == Vector2.DOWN:  # out the bottom, falling
			spawn("powerup", block.position + Vector2(0, 32.0 + 40.0), {"kind": kind, "pop_x": 0.0, "pop_y": 60.0})
		else:  # out the far side, sliding off
			spawn("powerup", block.position + Vector2(block.out.x * 64.0, 32.0),
				{"kind": kind, "pop_x": block.out.x * 220.0, "pop_y": -260.0})
		Sfx.play(&"item_appear", block.position)


func _on_block_broken(at: Vector2) -> void:
	Sfx.play(&"kick", at, 0.7)
	effect("poof", at)
	Juice.dust(_fx, at + Vector2(0, 20), 8, 0.0, 1.2)
	shake(2.0)


## A ground pound landing shakes the floor: enemies standing close get bumped
## over (like a block hit from below) and nearby players are bounced off their feet - with PvP on, shoved
## away and stunned (Pvp.pound_beside).
func _pound_shock(p: Player) -> void:
	var feet := p.position + Vector2(0, Tuning.FEET_Y)
	var wide := Tuning.POUND_REACH * PetGrowth.more(p.skills, "quake")
	var zone := Rect2(feet.x - wide, feet.y - 44.0, wide * 2.0, 52.0)
	for e in entities:
		if e.alive and e.active and e is Enemy and not e.dying and zone.intersects(e.hit_rect()):
			e.hit("bump", feet.x)
			if (e as Enemy).dying:
				pay_bounty(p, e)
		elif e.alive and e.active and (e.has_method("free_it") or e is Chest) and zone.intersects(e.hit_rect()):
			e.hit("pound", feet.x)  # (frees a caged friend, opens a chest)
	for o in players:
		if o != p and not o.dead and o.grounded and o.carrier == null and not o.is_warping() \
				and zone.intersects(o.body_rect()):
			if Pvp.pound_beside(self, p, o):
				continue
			o.launch(Tuning.POUND_BOUNCE)
			o.velocity.x += signf(o.position.x - p.position.x) * 160.0
	Vfx.sound(&"pound", p.position, p.color)
	shake(6.0)
	if p.mount != "":
		MountFx.pound(self, p)  # each mount slams down its own way
	Juice.ring(_fx, feet, Color(1.0, 0.95, 0.75, 0.9))


## Synced ground pounds (Mario Wonder): friends standing close together whose
## pounds land within SYNC_POUND_WINDOW of each other set off a shockwave that
## knocks out every enemy around them. More friends, bigger blast. Every pound
## landing (synced or not) is also passed to entities that listen for it
## (quake(group, center)): quake slabs and the dragon count who pounded together.
func _sync_pound(p: Player) -> void:
	p.pound_tick = tick_count
	var window := int(round(Tuning.SYNC_POUND_WINDOW * Net.TICK_HZ))
	var group: Array[Player] = [p]
	for o in players:
		if o != p and not o.dead and tick_count - o.pound_tick <= window \
				and absf(o.position.x - p.position.x) <= Tuning.SYNC_POUND_REACH \
				and absf(o.position.y - p.position.y) <= Tuning.SYNC_POUND_STEP:
			group.append(o)
	var center := Vector2.ZERO
	for g in group:
		center += g.position + Vector2(0, Tuning.FEET_Y)
	center /= group.size()
	for e in entities:
		if e.alive and e.has_method("quake"):
			e.quake(group, center)
	if group.size() < 2:
		return
	for g in group:
		g.sync_tick = tick_count
		Rumble.buzz(g.pad, Rumble.SYNC)
	Achievements.add("syncs")
	if group.any(func(g: Player) -> bool: return g.is_a_bot()) and group.any(func(g: Player) -> bool: return not g.is_a_bot()):
		Achievements.add("bot_syncs")
	var radius := Tuning.SYNC_POUND_RADIUS + Tuning.SYNC_POUND_RADIUS_EACH * (group.size() - 2)
	for e in entities:
		if e.alive and e is Enemy and not e.dying and center.distance_to(e.hit_rect().get_center()) <= radius:
			e.hit("sync", center.x)
	Pvp.shockwave(self, group, center, radius)
	Sfx.play(&"boom", center)
	Sfx.play(&"pound", center, 0.6)
	shake(10.0 + 2.0 * group.size())
	Juice.shockwave(_fx, center, radius)
	Juice.dust(_fx, center, 14 + 4 * group.size(), 0.0, 1.8)
	float_text("SYNC x%d!" % group.size(), center + Vector2(0, -110), Color(1.0, 0.9, 0.35))


## `p` may have just beaten enemy `e`: give them the point once (minigames).
func credit_kill(p: Player, e: Entity) -> void:
	if e is Enemy and e.dying and not e.credited:
		e.credited = true
		if minigame != null:
			minigame.on_enemy_kill(p, e)
		pay_bounty(p, e)


## `p` beat this one: counted for its Bounty Hunter, once.
func pay_bounty(p: Player, e: Enemy) -> void:
	if e.paid:
		return
	e.paid = true
	var owed := PetGrowth.bounty(p)
	if owed > 0:
		add_coins(owed, e.position, p)
		float_text("+%d" % owed, e.position + Vector2(0, -40), Color.GOLD)


## The bot achievements a knockout can count for.
func _count_bot_ko(a: Player, p: Player) -> void:
	if p.is_a_bot() and p.bot_traits & BotBrain.RIVAL != 0:
		if not a.is_a_bot():
			Achievements.add("rival_kos")
		elif a.bot_traits & BotBrain.PROTECTOR != 0:
			Achievements.add("bot_brawls")
	elif a.is_a_bot() and a.bot_traits & BotBrain.RIVAL != 0 and not p.is_a_bot():
		Achievements.add("bot_betrayals")


## A player was just knocked out (Player.die). Hit by another player shortly
## before (PvP)? Then it's that player's KO.
func on_player_down(p: Player) -> void:
	var by := p.last_hit_by if p.last_hit_t > 0.0 else -1
	p.last_hit_by = -1
	p.last_hit_t = 0.0
	if by >= 0 and by != p.slot:
		pvp_kos[by] = int(pvp_kos.get(by, 0)) + 1
		var a := _player(by)
		if a != null and minigame == null:  # (knocked out by a friend - a throw into harm, a hit: hurting others)
			faith_deed(a, false, "%s knocked out %s - hurting others. \"Love your neighbor as yourself.\" - Matthew 22:39"
				% [Session.tag_of(a.slot), Session.tag_of(p.slot)])
		hud.flash("%s knocked out %s!" % [Session.tag_of(by), Session.tag_of(p.slot)], 1.6, Hud.portrait(a.color, a.slot) if a != null else null,
			Session.look_color(a.color) if a != null else Hud.BAD)
		if a != null:
			_count_bot_ko(a, p)
	if minigame != null:
		minigame.on_down(p, by)


## `kind`: the coin's look (CoinKinds): a red one dings higher with a bigger sparkle.
func add_coins(n: int, at: Vector2, by: Player = null, kind := "coin") -> void:
	var extra := PetGrowth.extra_coins(by, n) if by != null else 0
	var each := PetGrowth.shared(by, n) if by != null else 0  # (Share the Love: a coin for every friend - or for you, alone)
	if each > 0 and players.size() < 2:
		extra += each
	elif each > 0 and not from_editor:
		for q in players:
			if q.slot != by.slot:
				Session.add_coins(q.slot, each)
				Vfx.spawn("sparkle_pop", q.position + Vector2(0, -24), q.color, {scale = 0.8})
	if extra > 0:
		n += extra
		Vfx.spawn("sparkle_pop", at + Vector2(0, -24), -1, {scale = 0.9})
		Sfx.play(&"coin", at, 1.5)
	if by != null and not from_editor:
		Session.add_coins(by.slot, n)  # into whoever grabbed it's own wallet
	Achievements.add("coins", n)
	if by != null and by.is_a_bot():
		Achievements.add("bot_coins", n)
	if minigame != null:
		minigame.on_coin(by, n, at)
	coins += n
	Sfx.play(&"coin", at, CoinKinds.pitch(kind))
	if CoinKinds.sparkle(kind) > 1.0:
		Vfx.spawn("sparkle", at, -1, {scale = 0.8 * CoinKinds.sparkle(kind)})
		Vfx.spawn("sparkle_pop", at, -1, {scale = 0.6})
	else:
		effect("sparkle", at)
	if lives_on:
		coin_meter += n
		while coin_meter >= Tuning.COINS_PER_LIFE:
			coin_meter -= Tuning.COINS_PER_LIFE
			for p in players:
				one_up(p, p.position + Vector2(0, -80))
			hud.flash("%d coins - 1-UP for everyone!" % Tuning.COINS_PER_LIFE, 1.8, Art.icon("power_1up"), Hud.GOOD)
	_show_totals()


## The coin drop rule: a hit knocks coins out of `p`'s wallet (a quarter, at
## least 3, at most COIN_DROP_MAX), Sonic style: they burst out in an arc (a
## bit more away from the hit, `away`) and bounce about for a few seconds, for
## anyone to grab, them included. Deterministic: the spread is the same everywhere.
func scatter_coins(p: Player, away := 0.0) -> void:
	if p == null or from_editor or not bool(Session.rule("coin_drop")):
		return
	var have := Session.coins_of(p.slot)
	var n := mini(have, clampi(have / 4, 3, Tuning.COIN_DROP_MAX))
	if n <= 0:
		return
	Session.add_coins(p.slot, -n)
	for i in n:
		var a := lerpf(-2.5, -0.64, (i + 0.5) / n)  # fanned over the top half
		var sp := Tuning.COIN_DROP_SPEED * (0.7 + 0.1 * ((i * 7) % 4))
		spawn("loose_coin", p.position + Vector2(0, -24), {"vx": DetMath.cos(a) * sp + away * 70.0, "vy": DetMath.sin(a) * sp})
	Sfx.play(&"coins_lost", p.position)
	Vfx.spawn("sparkle_pop", p.position + Vector2(0, -30), -1, {scale = 0.9})
	Vfx.spawn("coins", p.position + Vector2(0, -30))
	float_text("-%d" % n, p.position + Vector2(0, -80), Color(1.0, 0.85, 0.3))


## The coin counter shows the 1-up meter when lives are on (NSMBW), else this level's coins.
func _show_totals() -> void:
	var team := 0  # (the top bar: every player's wallet added up, as the 3D parts' team coins)
	for p in players:
		team += Session.coins_of(p.slot)
	hud.set_totals(team, medals, rescued, rescue_total)
	hud.set_seeds(seed_found(), seeds_total, Session.seed_sheet(level_key))
	hud.set_greens(green_found(), greens_total)
	hud.set_scrolls(scrolls_found(), scrolls_total)


const CROWN_NAMES := ["Gold", "Silver", "Bronze"]  # a level's three crowns (the save still calls them medals)
var seeds_run := 0     # (bits, by n) found this run: a playtest keeps them only here
var seeds_total := 0   # how many the level has


# ============================================================================
# 3D parts of a level (its sections, or the whole of a 3D level): what's found in them is the level's
# ============================================================================

var _section_t0 := 0             # the tick the section opened on (the level's clock runs on in there)
var _section_game_over := false  # everyone ran out of lives in there


## The crowns, seeds and caged sprouts in the level's 3D sections count toward its totals too.
func _count_section_finds() -> void:
	for key: String in level.sections:
		var m: Variant = level.sections[key]
		if not m is Dictionary:
			continue
		for e: Variant in (m as Dictionary).get("entities", []):
			if not e is Dictionary:
				continue
			match str((e as Dictionary).get("type", "")):
				"green_coin":
					greens_total += 1
				"scroll":
					scrolls_total += 1
				"captive":
					rescue_total += 1
					var v := int((e as Dictionary).get("sprout", -1))
					if v < 0 or v >= Followers.CAGE_VARIANTS:
						var c: Variant = (e as Dictionary).get("cell", [0, 0])
						v = posmod(int(c[0]) * 7 + int(c[1]) * 3, Followers.CAGE_VARIANTS) if c is Array and (c as Array).size() >= 2 else 0
					rescue_kinds.append(v)
				"seed":
					if not _seed_base.has(key):
						_seed_base[key] = seeds_total
					seeds_total += 1


var _seed_base := {}  # section -> the seeds in the parts before it (one laid out without a number takes the next: seed_base)


## Where the numbering of unnumbered seeds starts in a 3D section (its map's path, "level#section").
func seed_base(path: String) -> int:
	return int(_seed_base.get(path.get_slice("#", 1), 0))


## Everyone playing who isn't a bot.
func human_slots() -> Array:
	var out := []
	for q in players:
		if not BotBrain.is_bot(int(_devices.get(q.slot, 0))):
			out.append(q.slot)
	return out


## Something found in a 3D section, for the level (the same as its 2D twin, without the level's own
## screen, which is away): kind "medal" (n 1-3), "seed" (n), "captive" (n = the sprout), "golden" (n = the
## world). `slot` found it. Returns what the section's screen says.
func section_got(kind: String, n: int, slot: int) -> String:
	var p := _player(slot)
	match kind:
		"medal":
			medals[clampi(n - 1, 0, 2)] = true
			return "%s crown!" % CROWN_NAMES[clampi(n - 1, 0, 2)]
		"seed":
			return seed_got(n)
		"captive":
			rescued += 1
			Achievements.add("sprouts")
			var v := posmod(n, Followers.CAGE_VARIANTS)
			if p != null:
				followers.add(p.position + Vector2(0, -6), v, p)
			var met := p != null and Session.add_pet(slot, v)
			if not met:
				PetGrowth.again(slot, v)
			return ("%s met %s! (%d / %d)" % [Session.tag_of(slot), Followers.NAMES[v], rescued, rescue_total]) if met \
				else "Rescued %s! (%d / %d)" % [Followers.NAMES[v], rescued, rescue_total]
		"golden":
			var v := Followers.hidden_of_world(n)
			var fresh := Session.find_for_all("pets", v, human_slots())
			if not fresh:
				PetGrowth.again(slot, v)
			if p != null:
				followers.add(p.position + Vector2(0, -6), v, p)
			Achievements.add("golden_sprouts")
			Session.award_sticker("gold_rush")
			return ("You found %s! It joins %s, with 5 treats!" % [Followers.NAMES[v], Session.tag_of(slot)]) if fresh \
				else "%s found %s again!" % [Session.tag_of(slot), Followers.NAMES[v]]
	return ""


## Knocked out in a 3D section (no power-up left, or into the sea): with lives on, it costs a life as in the
## level; when everyone's out, it's game over, right there.
func section_ko(slot: int) -> void:
	if not lives_on or section == null:
		return
	var p := _player(slot)
	if p == null:
		return
	p.lives = maxi(p.lives - 1, 0)
	Session.lives[slot] = p.lives
	SoulLight.lost_life(slot)
	if players.all(func(q: Player) -> bool: return q.lives <= 0) and not _section_game_over:
		_section_game_over = true
		section.level_over(-1)  # (it goes at the end of its tick, on every machine alike)

## Seed `n` found: kept there and then (each is there once), with a word of it as a green coin has.
func collect_seed(n: int, at: Vector2) -> void:
	var text := seed_got(n)
	if text != "":
		var sheet := Session.seed_sheet(level_key)
		Sfx.play(StringName(sheet), at)
		hud.flash(text, 1.6, Art.icon(sheet), Hud.GOOD)
	effect("sparkle", at)
	_show_totals()


func has_seed(n: int) -> bool:
	return seeds_run & (1 << (n - 1)) != 0 or Session.has_seed(level_key, n)


## How many of this level's seeds have been found, this run or before.
func seed_found() -> int:
	return mini(Seeds.count(seeds_run | int(Session.seed_finds.get(level_key, 0))), seeds_total)


## Seed `n` taken (here, or in a 3D section: MapThings): what to say ("" for one found before).
func seed_got(n: int) -> String:
	if has_seed(n):
		return ""
	seeds_run |= 1 << (n - 1)
	Session.add_seed(level_key, n)
	return Session.seed_words(Session.world_index_of(level_key), seed_found(), seeds_total)


## The world's hidden pet: it joins whoever found it straight away (and everyone playing has
## met it: it's saved there and then, not at the goal).
func collect_golden(e: Entity, p: Player) -> void:
	if p != null:
		SoulLight.lift(p.slot, SoulLight.FIND)
	var v := Followers.hidden_of_world(int(e.prop("world", maxi(Session.world_index_of(level_key), 0))))
	var fresh := Session.find_for_all("pets", v, human_slots())
	if not fresh and p != null:
		PetGrowth.again(p.slot, v)
	followers.add(e.position + Vector2(0, -6), v, p)
	Achievements.add("golden_sprouts")
	Session.award_sticker("gold_rush")
	Sfx.play(&"star", e.position)
	Sfx.play(&"rescue", e.position, 1.2)
	effect("sparkle", e.position)
	hud.flash(("You found %s! It joins %s, with 5 treats!" % [Followers.NAMES[v], Session.tag_of(p.slot)]) if fresh
		else "%s found %s again!" % [Session.tag_of(p.slot), Followers.NAMES[v]], 2.4, Hud.pet_icon(v), Color(1.0, 0.85, 0.3))


func collect_medal(n: int, at: Vector2, who: Player = null) -> void:
	for p in players:
		if who == null or p == who:
			SoulLight.lift(p.slot, SoulLight.FIND)
	if n == CoinKinds.GREEN_CROWN:
		_collect_green_crown(at, who)
		return
	medals[n - 1] = true
	Sfx.play(&"medal", at)
	effect("sparkle", at)
	if who != null and not who.dead:  # held up overhead a moment, light bursting behind it (CrownGet)
		who.cheer_t = Player.CHEER_TIME
		CrownGet.start_2d(self, who, n, at, Player.CHEER_TIME)
	hud.flash("%s crown!" % CROWN_NAMES[clampi(n - 1, 0, 2)], 1.4, Art.crown_icon(n), Hud.GOOD)
	_show_totals()


# ============================================================================
# Green coins (CoinKinds): ten hidden in each level; all of them bring out a green crown
# ============================================================================

var greens_total := 0   # the level's green coins (its 2D part's and its 3D sections')
var greens_run := 0     # (bits, by n) found this run: a playtest keeps them only here


## The level's place in the save's green coins ("" when playtesting: nothing kept).
func green_place() -> String:
	return "" if from_editor else level_key


func has_green(n: int) -> bool:
	return greens_run & (1 << (n - 1)) != 0 or Session.has_green(green_place(), n)


func green_found() -> int:
	var c := 0
	for i in CoinKinds.GREEN_PER_PLACE:
		c += int(has_green(i + 1))
	return c


## How many bring out the crown: all ten (fewer only in a level made with fewer).
func greens_needed() -> int:
	return mini(CoinKinds.GREEN_PER_PLACE, greens_total) if greens_total > 0 else CoinKinds.GREEN_PER_PLACE


## Green coin `n` taken (here, or in a 3D section: MapThings) at `at`. The one that makes ten brings out the green
## crown right there. Returns what to say.
func green_got(n: int, slot: int) -> String:
	var fresh := not has_green(n)
	greens_run |= 1 << (n - 1)
	Session.add_green(green_place(), n)
	var found := green_found()
	_show_totals()
	var text := "Green coin!  (%d / %d)" % [found, greens_needed()]
	if fresh and found >= greens_needed() and not Session.has_green_crown(green_place()) and not _green_crown_out:
		_green_crown_out = true
		text = "All the green coins! A green crown appeared!"
	return text if fresh or slot < 0 else "Green coin  (%d / %d)" % [found, greens_needed()]


var _green_crown_out := false   # the green crown's out (or taken) this run

var scrolls_total := 0  # the level's verse scrolls (its 2D part's and its 3D sections')
var scrolls_run := 0    # (bits, by n) found this run: a playtest keeps them only here


func has_scroll(n: int) -> bool:
	return scrolls_run & (1 << (n - 1)) != 0 or (green_place() != "" and Session.faith_scroll(green_place(), n - 1))


func scrolls_found() -> int:
	var c := 0
	for i in 8:
		c += int(has_scroll(i + 1))
	return mini(c, scrolls_total)


## Verse scroll `n` found (here, or in a 3D section: MapThings) by `slot`: kept (the achievements' Faith tab), and a good deed. Returns what
## to say, and the verse read aloud.
func scroll_got(n: int, slot: int) -> Array[String]:
	var fresh := not has_scroll(n)
	scrolls_run |= 1 << (n - 1)
	if green_place() != "":
		Session.faith_add_scroll(green_place(), n - 1)
	if fresh:
		faith_deed(_player(slot), true, "")
	_show_totals()
	var v := MapFaith.level_verse(level_key, n)
	return ["%s  (%d / %d in this level)\n%s" % ["A verse scroll!" if fresh else "A verse scroll", scrolls_found(), scrolls_total, Scripture.line(v)],
		MapFaith.verse_aloud(v)]


func collect_scroll(n: int, at: Vector2, p: Player) -> void:
	if p != null:
		SoulLight.lift(p.slot, SoulLight.FIND)
	var said := scroll_got(n, p.slot if p != null else -1)
	var pic := VerseWax.icon(MapFaith.level_place(level_key, n))  # (its verse's own stamp)
	Sfx.play(&"medal", at)
	effect("sparkle", at)
	if p != null and not p.dead:  # held up overhead a moment, as a crown is
		p.cheer_t = Player.CHEER_TIME
		CrownGet.start_item_2d(self, p, pic, at, Player.CHEER_TIME)
	hud.flash_read(said[0], said[1], 5.0, pic, Color(1.0, 0.85, 0.4))


## A deed in a level (as MapFaith's on an island): kept, a dark one a burden till they repent at a chapel and do
## something good. Not in a versus game, the editor's playtest, or for a bot (it only follows). The sim's.
func faith_deed(p: Player, light: bool, text: String) -> void:
	if p == null or p.is_a_bot() or minigame != null or from_editor:
		return
	var was := Session.faith_burdened(p.slot)
	Session.faith_deed(p.slot, light)
	if not light:
		SoulLight.sin(p.slot)
		if text != "":
			hud.flash_read("%s\n%s" % [text, Session.faith_after_sin()], text, 4.0, null, Color(0.55, 0.35, 0.75))
	elif was and not Session.faith_burdened(p.slot):
		hud.flash("%s's burden is lifted - forgiven!" % Session.tag_of(p.slot), 2.5, null, Hud.GOOD)


const CARRY_DEED := 4.0     # carrying a friend on your head this long (on the move): a good deed, once a level
const NEGLECT_REACH := 640.0
var _carry_t := {}          # slot -> seconds carrying a friend this level (-1: its deed's done)
var _neglect_t := {}        # slot of a friend in a bubble -> seconds with someone near and no help

## The deeds a level watches for as it goes (as MapFaith's on the islands): carrying a friend along, a good deed;
## leaving a friend in their bubble with you right there, neglect ("Share each other's burdens").
func _deeds_tick(dt: float) -> void:
	for p in players:
		if float(_carry_t.get(p.slot, 0.0)) >= 0.0 and p.carried != null and not p.dead and absf(p.velocity.x) > 40.0:
			_carry_t[p.slot] = float(_carry_t.get(p.slot, 0.0)) + dt
			if float(_carry_t[p.slot]) >= CARRY_DEED:
				_carry_t[p.slot] = -1.0
				faith_deed(p, true, "")
				if not p.is_a_bot():
					hud.flash("%s carried a friend along: a good deed.  \"Share each other's burdens.\" - Galatians 6:2"
						% Session.tag_of(p.slot), 2.5, null, Color(1.0, 0.82, 0.4))
		if not p.bubble:
			_neglect_t.erase(p.slot)
			continue
		var near: Array[Player] = []
		for q in players:
			if q != p and not q.dead and not q.bubble and q.position.distance_to(p.position) < NEGLECT_REACH:
				near.append(q)
		if near.is_empty():
			continue
		var was := float(_neglect_t.get(p.slot, 0.0))
		_neglect_t[p.slot] = was + dt
		if was < MapFaith.NEGLECT_TIME and was + dt >= MapFaith.NEGLECT_TIME:
			for q in near:
				faith_deed(q, false, "%s left %s in their bubble with no help: neglect. \"Share each other's burdens.\" - Galatians 6:2"
					% [Session.tag_of(q.slot), Session.tag_of(p.slot)])


## Three Light coins and three Dark ones in every level (each version its own): the level's own if it has any, else
## placed here on its ground, spread along it - the Light ones in every other sixth, the Dark ones between.
func _place_realm_coins() -> void:
	if not level.minigame.is_empty() or level.width < 24 or not Session.experimental():
		return
	if level.entity_defs.any(func(d: Dictionary) -> bool: return str(d.get("type", "")) in ["light_coin", "dark_coin"]):
		return
	for seg in 6:
		var x0 := 4 + (level.width - 8) * seg / 6
		var x1 := 4 + (level.width - 8) * (seg + 1) / 6
		var spots: Array[Vector2i] = []
		for cx in range(x0, x1):
			var top := -1
			for cy in level.height:
				if Level.STANDABLE.contains(level.ch_str(cx, cy)):
					top = cy
					break
			if top >= 3 and level.ch_str(cx, top - 1) == "." and level.ch_str(cx, top - 2) == "." \
					and not level.in_water(Level.cell_rect(Vector2i(cx, top - 1)).get_center()) \
					and absi(cx - level.spawn_cell.x) > 3:
				spots.append(Vector2i(cx, top - 2))
		if spots.is_empty():
			continue
		var c := spots[(seg * 7 + level.width * 3 + level.height) % spots.size()]
		var at := Level.cell_rect(c).get_center() + Vector2(0, 20)
		_create({"type": "dark_coin" if seg % 2 == 1 else "light_coin", "px": at.x, "py": at.y, "n": seg / 2 + 1})


## The level's version: "light", "dark", or "" (from the lobby).
func realm_name() -> String:
	return Lighting.realm()


## Does a Light (or Dark) coin show all round here? In its own version of the level.
func realm_coin_shown(dark: bool) -> bool:
	return realm_name() == ("dark" if dark else "light")


## Can `p` take a Light (or Dark) coin? In its own version, or on its side (a burdened player: Dark ones; a
## player of Light: Light ones) - their circle shows it. (The sim's: a burden is Session.faith's, the same everywhere.)
func realm_coin_for(p: Player, dark: bool) -> bool:
	return realm_coin_shown(dark) or Session.faith_burdened(p.slot) == dark


func collect_realm_coin(dark: bool, n: int, at: Vector2, p: Player) -> void:
	var place := green_place()
	var fresh := not Session.realm_coin(place, dark, n)
	Session.add_realm_coin(place, dark, n)
	if p != null:
		SoulLight.lift(p.slot, SoulLight.FIND)
	Sfx.play(&"coin", at, 0.8 if dark else 1.6)
	Vfx.spawn("sparkle", at, -1, {scale = 1.2})
	var found := Session.realm_coins_found(place, dark)
	var kind := "Dark" if dark else "Light"
	hud.flash("%s coin!  (%d / 3)" % [kind, found], 1.8, Art.icon("coin_silver" if dark else "coin"),
		Color(0.65, 0.45, 1.0) if dark else Color(1.0, 0.8, 0.35))
	if fresh and found == 3 and p != null:
		one_up(p, at)
		hud.flash("All three %s coins! A 1-UP!" % kind, 2.2, null, Hud.GOOD)


func collect_green(n: int, at: Vector2, p: Player) -> void:
	if p != null:
		SoulLight.lift(p.slot, SoulLight.FIND)
	var was_out := _green_crown_out
	var text := green_got(n, p.slot if p != null else -1)
	Sfx.play(&"coin", at, CoinKinds.pitch(CoinKinds.GREEN))
	Vfx.spawn("sparkle", at, -1, {scale = 1.1})
	Vfx.spawn("sparkle_pop", at, -1, {scale = 0.6})
	hud.flash(text, 1.6, Art.icon(CoinKinds.GREEN), Color(0.4, 0.9, 0.45))
	if _green_crown_out and not was_out:  # the tenth: the crown, where it was
		spawn("medal", at + Vector2(0, 6), {"n": CoinKinds.GREEN_CROWN})
		Sfx.play(&"secret", at)


func _collect_green_crown(at: Vector2, who: Player) -> void:
	_green_crown_out = true
	Session.add_green_crown(green_place())
	Sfx.play(&"medal", at)
	effect("sparkle", at)
	if who != null and not who.dead:
		who.cheer_t = Player.CHEER_TIME
		CrownGet.start_2d(self, who, CoinKinds.GREEN_CROWN, at, Player.CHEER_TIME)
	hud.flash("Green crown!", 1.8, Art.crown_icon(CoinKinds.GREEN_CROWN), Hud.GOOD)
	_show_totals()


## A save that found all its green coins but left before taking the crown: it waits where the last one was.
func _green_crown_waiting() -> void:
	var place := green_place()
	if place == "" or Session.has_green_crown(place) or greens_total <= 0 or green_found() < greens_needed():
		return
	var last: Entity = null
	for e in entities:
		if e.type == "green_coin" and (last == null or int(e.get("n")) > int(last.get("n"))):
			last = e
	if last != null:
		_green_crown_out = true
		spawn("medal", last.position + Vector2(0, -10), {"n": CoinKinds.GREEN_CROWN})


func rescue(e: Entity) -> void:
	rescued += 1
	var freer: Player = null
	for q in players:
		if not q.dead and (freer == null or q.position.distance_squared_to(e.position) < freer.position.distance_squared_to(e.position)):
			freer = q
	if freer != null:
		faith_deed(freer, true, "")  # (setting a captive free: a good deed)
	Achievements.add("sprouts")
	var v := posmod(int(e.get("variant")), Followers.CAGE_VARIANTS)
	var leader := followers.nearest_leader(e.position)
	followers.add(e.position + Vector2(0, -6), v, leader)
	Sfx.play(&"rescue", e.position)
	var met := leader != null and Session.add_pet(leader.slot, v)  # a kind they hadn't met: into their Pets
	if leader != null and not met:
		PetGrowth.again(leader.slot, v)  # (one they have: it learns from it)
	hud.flash(("%s met %s! (%d / %d)" % [Session.tag_of(leader.slot), Followers.NAMES[v], rescued, rescue_total]) if met
		else "Rescued %s! (%d / %d)" % [Followers.NAMES[v], rescued, rescue_total], 1.8,
		Hud.pet_icon(v), Hud.GOOD)
	_show_totals()


func reach_checkpoint(e: Entity) -> void:
	if e.position.x > _checkpoint_pos.x:
		_checkpoint_pos = e.position
	hud.flash("Checkpoint!  " + Scripture.blessing(), 1.6, Art.icon("checkpoint"))
	Sfx.play(&"checkpoint")


func powered_up(p: Player, kind: String, at: Vector2) -> void:
	Achievements.add("powerups")
	hud.flash("%s  %s!" % [Session.tag_of(p.slot), POWER_NAMES.get(kind, kind)], 1.0, PowerLooks.icon(kind), Session.look_color(p.color))
	Vfx.sound(&"star" if kind == "star" else (&"twin_split" if kind == "twin" else &"powerup"), at, p.color)


## The boss of the arena in progress, for a camera that frames it with the players.
func _boss_focus() -> Rect2:
	if arena_rect.size.x <= 0.0:
		return Rect2()
	for e in entities:
		if e.alive and e.type.begins_with("boss_") and not e.dying and arena_rect.has_point(e.position):
			return e.camera_rect() if e.has_method("camera_rect") else e.hit_rect()
	return Rect2()


func arena_begin(a: Entity) -> void:
	arena_rect = a.rect
	for c: StageCamera in cams.values():
		c.lock_to(arena_rect, bool(a.prop("fit", false)))
	for p in players:
		if p.dead or p.carrier != null or arena_rect.has_point(p.position):
			continue
		# Place players in the CENTER of the arena (safe from doors on the edges)
		var center_x := arena_rect.position.x + arena_rect.size.x * 0.5
		var center_y := arena_rect.position.y + arena_rect.size.y * 0.5
		# Spread players out horizontally around the center
		var offset_x := (p.slot % 8 - 3.5) * 64.0
		var ride: Entity = p.mount_ent  # (a rider keeps their mount: place() would send it home)
		p.place(_free_spot(Vector2(center_x + offset_x, center_y)), false)  # (never inside the arena's rock)
		if ride != null and is_instance_valid(ride) and ride.alive:
			ride.position = p.position + Vector2(0, Tuning.FEET_Y)
			ride.set(&"rider", p)
			ride.visible = false
			p.mount_on(ride)
	_intro_boss = _arena_boss(a)
	var info: Array = BOSS_INFO.get(_intro_boss.type if _intro_boss != null else "", [])
	if info.is_empty():
		hud.flash("BOSS!", 1.6, null, Hud.BAD)
		Sfx.play(&"roar")
		Music.play("boss", 0.6)
		return
	boss_intro = Tuning.BOSS_INTRO
	Music.play(str(info[2]), 0.4)
	hud.boss_intro(str(info[0]), str(info[1]), Tuning.BOSS_INTRO)
	Sfx.play(&"boss_sting")


## The boss an arena is for: its channel's boss, else the nearest one.
func _arena_boss(a: Entity) -> Entity:
	var best: Entity = null
	var best_d := INF
	for e in entities:
		if not e.alive or not e.type.begins_with("boss_") or e.dying:
			continue
		var d := e.position.distance_to(a.rect.get_center())
		if int(e.prop("channel", 9)) == int(a.prop("channel", 9)):
			d -= 100000.0
		if d < best_d:
			best_d = d
			best = e
	return best


## The intro: everyone stands still; partway in the boss shows off its move and
## roars; Jump (after a moment) skips. The fight starts when it ends.
func _tick_boss_intro(dt: float) -> void:
	var was := boss_intro
	boss_intro = maxf(boss_intro - dt, 0.0)
	var into := Tuning.BOSS_INTRO - boss_intro
	if into > Tuning.BOSS_INTRO_SKIP and players.any(func(p: Player) -> bool: return p.input.just(InputFrame.JUMP)):
		boss_intro = 0.0
	for p in players:
		p.input = InputFrame.empty()
	var boss := _intro_boss if _intro_boss != null and is_instance_valid(_intro_boss) else null
	var show_at := Tuning.BOSS_INTRO - 0.7
	if boss != null and was > show_at and boss_intro <= show_at:  # the boss shows off (presentation)
		boss.play(str(BOSS_INFO.get(boss.type, ["", "", "", "idle"])[3]))
		Sfx.play(&"roar", boss.position)
		shake(10.0)
	if boss_intro <= 0.0:
		hud.end_boss_intro()
		hud.flash("FIGHT!", 1.0, null, Hud.BAD)
		if boss != null:
			boss.active = true
		_intro_boss = null


func arena_end(_a: Entity) -> void:
	arena_rect = Rect2()
	boss_intro = 0.0
	for c: StageCamera in cams.values():
		c.unlock()
	Music.play(level_track(), 2.0)


func boss_defeated(ch: int, at: Vector2, boss := "") -> void:
	Achievements.add("bosses")
	SoulLight.boss(players.map(func(q: Player) -> int: return q.slot))  # (everyone's circle bright)
	for q in players:
		faith_deed(q, true, "")  # (evil overcome: a good deed for all)
	# two bosses in one arena (the islands' bonus rematches): the gates open when the last one's down
	var left := 0
	for e in entities:
		if not str(e.get("type")).begins_with("boss_"):
			continue  # (not every entity is an Entity: guides are NPCs)
		if e.alive and not e.dying and int(e.prop("channel", 9)) == ch and int(e.get("hp")) > 0:
			left += 1
	if left == 0:
		_bosses_down[ch] = true
		hud.flash("Boss defeated!", 2.5, Art.icon("sparkle"), Hud.GOOD)
	else:
		hud.flash("One down, one to go!", 2.5, Art.icon("sparkle"), Hud.GOOD)
	var pet := Session.unlock_boss_pet(boss)  # (its own pet, for everyone playing)
	if pet >= 0:
		hud.flash("Everyone met %s! (a new pet)" % Followers.NAMES[pet], 3.0, Hud.pet_icon(pet), Hud.GOOD)
	Sfx.play(&"boss_down", at)
	for i in 10:
		spawn("coin", at + Vector2((i - 4.5) * 40.0, -40.0 - (i % 2) * 40.0))


func boss_is_down(ch: int) -> bool:
	return _bosses_down.has(ch)


## One-shot visual effect (presentation only).
func effect(sheet: String, at: Vector2) -> void:
	# the library's effects stand in for the old generated ones (Vfx)
	var fx: String = {"poof": "poof", "sparkle": "sparkle"}.get(sheet, "")
	if fx != "" and Vfx.spawn(fx, at, -1, {scale = 0.8 if fx == "sparkle" else 0.9}) != null:
		return
	var s := Art.sprite(sheet)
	s.offset = Vector2.ZERO
	s.position = at
	s.animation_finished.connect(s.queue_free)
	_fx.add_child(s)


## Rising, fading text ("1UP"). Presentation only.
func float_text(text: String, at: Vector2, color := Color.WHITE) -> void:
	var t := FloatText.new()
	t.text = text
	t.color = color
	t.position = at
	_fx.add_child(t)


class FloatText extends Node2D:
	var text := ""
	var color := Color.WHITE
	var _t := 0.0

	func _ready() -> void:
		material = Lighting.unlit()
		z_index = 120

	func _process(delta: float) -> void:
		_t += delta
		position.y -= 60.0 * delta
		modulate.a = clampf(2.0 - _t * 1.6, 0.0, 1.0)
		var cam := get_viewport().get_camera_2d()
		scale = Vector2.ONE / maxf(cam.zoom.x if cam != null else 1.0, 0.01)
		if _t > 1.3:
			queue_free()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_string_outline(font, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 8, Color.BLACK)
		draw_string(font, Vector2(-w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, color)


func shake(amount: float) -> void:
	if Session.settings.get("shake", true):
		_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	if section != null:
		return
	_place_title(delta)
	_net_controls_step()  # (online: this machine's own Controls page, over the game)
	_net_bots.step(delta)  # (...and its own Bots page)
	# Extra look-ahead, presentation only (the camera's position, which the sim
	# reads for play-area edges, keeps its own smaller look-ahead): further
	# ahead on a sprint, and down when the group drops fast.
	var tracked := _tracked_players()
	var v := Vector2.ZERO
	for p in tracked:
		v += p.velocity
	if not tracked.is_empty():
		v /= tracked.size()
	var want := Vector2(clampf(v.x / Tuning.RUN_SPEED, -1.0, 1.0) * 70.0,
		clampf((v.y - 500.0) / 700.0, 0.0, 1.0) * 120.0)
	_look_fx = _look_fx.lerp(want, 1.0 - DetMath.exp(-2.0 * delta))
	if _shake > 0.0:
		_shake = maxf(_shake - delta * 40.0, 0.0)
	var jolt := Vector2(_fx_rng.randf_range(-1, 1), _fx_rng.randf_range(-1, 1)) * _shake if _shake > 0.0 else Vector2.ZERO
	camera.offset = _look_fx + jolt
	camera.view_cam.offset = camera.offset


# ============================================================================
# Pause / results / disconnects
# ============================================================================

func _unhandled_key_input(event: InputEvent) -> void:
	if StageCamera.zoom_key(event, self):  # (- / +: the camera zoom, without opening Graphics)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and StageCamera.zoom_key(event, self):  # (the mouse wheel: the same)
		get_viewport().set_input_as_handled()


func _pause_options() -> Array[String]:
	var opts: Array[String] = ["Resume", "Chat", "Restart level", "Achievements", "Controls", "Bots"]  # (online, Bots is your own page)
	opts.append("Graphics")  # (yours: the screen and how everything looks; under Bots, over Settings)
	opts.append("Settings")  # (online too: yours, changed on your machine only)
	opts.append("Game rules")  # (online: the host's; the host's changes count from the next level)
	if can_drop_out():
		opts.append("Drop out")
	opts.append("Back to editor" if from_editor else ("Back to hub" if _in_hub() else ("Back to map" if _to_map() else "Back to lobby")))
	return opts


## Options that throw the run away need a second press (button mashers welcome).
static func needs_confirm(option: String) -> bool:
	return option == "Restart level" or option.begins_with("Back to") or option == "Drop out"


# ============================================================================
# 2D hubs: fast travel and named places (as the islands')

const TRAVEL_HOLD_TICKS := 60   # P1 holding LB / RB this long: the group hops to the previous / next open door
const TRAVEL_SHOW_TICKS := 12   # (the ring shows after this; a tap shorter than this is LB's bubble)
var _title_base := ""
var _place := ""
var _place_t := 0.0
var _travel_ticks := 0
var _travel_dir := 0
var _travel_spent := false
var _travel_tap := false        # this tick: P1 let go of a short LB tap (their bubble, in a hub)
var _travel_ring: Node2D = null
var _travel_had: Array = [null, null]  # (what P1 held and carried as the hold began: a change means it was a grab)
var _hub_doors_cache: Array = []


## This level is a 2D hub (it has doors) and not a playtest of something else: fast travel works.
func _hub_travel_on() -> bool:
	return section == null and minigame == null and not _hub_door_list().is_empty()


## The level's doors, left to right (then top to bottom): fast travel's order.
var _hub_doors_n := -1


func _hub_door_list() -> Array:
	if _hub_doors_cache.is_empty() and _hub_doors_n != _made:  # (a level with none: looked for again only once something's made)
		_hub_doors_n = _made
		for e in entities:
			if e.type in HUB_DOORS:
				_hub_doors_cache.append(e)
		_hub_doors_cache.sort_custom(func(a: Entity, b: Entity) -> bool:
			return a.position.x < b.position.x or (a.position.x == b.position.x and a.position.y < b.position.y))
	return _hub_doors_cache


## P1 holding LB / RB (Q / R) in a hub: a ring fills over them, and at TRAVEL_HOLD_TICKS everyone hops to the
## previous / next open door. Ticks of synced input, so every machine hops on the same tick.
func _tick_hub_travel() -> void:
	_travel_tap = false
	if state != State.PLAYING or _own == null or _own.is_open(Session.lead_slot()) or not _hub_travel_on():
		_travel_ticks = 0
		_travel_dir = 0
		return
	var p0: Player = null
	for p in players:
		if p.slot == Session.lead_slot():
			p0 = p
	var dir := 0
	if p0 != null and not p0.dead and not p0.is_warping():
		dir = 1 if p0.input.is_held(InputFrame.NEXT) else (-1 if p0.input.is_held(InputFrame.PREV) else 0)
		if dir != 0 and dir == _travel_dir and (p0.held_prop != _travel_had[0] or p0.carried != _travel_had[1]):
			_travel_spent = true  # (that RB picked something or someone up: a grab, not fast travel)
	if dir == 0:
		if _travel_dir == -1 and not _travel_spent and _travel_ticks > 0 and _travel_ticks < TRAVEL_SHOW_TICKS:
			_travel_tap = true  # (a short LB tap: P1's bubble)
		_travel_ticks = 0
		_travel_dir = 0
		_travel_spent = false
	else:
		if dir != _travel_dir:
			_travel_dir = dir
			_travel_ticks = 0
			_travel_spent = false
			_travel_had = [p0.held_prop, p0.carried]
		if p0.stack_drive and p0.input.is_held(InputFrame.GRAB):
			_travel_spent = true  # (a pad's RB, up on a stack of bots: that's to unstack)
		if not _travel_spent:
			_travel_ticks += 1
		if not _travel_spent and _travel_ticks >= TRAVEL_HOLD_TICKS:
			_travel_spent = true
			_travel_ticks = 0
			_hub_hop(p0, dir)
	_show_hub_ring(p0)


## Everyone to the next open door past P1 that way (wrapping round), standing in front of it.
func _hub_hop(p0: Player, dir: int) -> void:
	var open := _hub_door_list().filter(func(e: Entity) -> bool: return not e.has_method("is_open") or e.is_open())
	if open.is_empty():
		return
	var to: Entity = null
	if dir > 0:
		for e: Entity in open:
			if e.position.x > p0.position.x + 40.0:
				to = e
				break
		if to == null:
			to = open[0]
	else:
		for k in range(open.size() - 1, -1, -1):
			if open[k].position.x < p0.position.x - 40.0:
				to = open[k]
				break
		if to == null:
			to = open[open.size() - 1]
	var gap := minf(44.0, 440.0 / float(maxi(players.size() / 2, 1)))
	var i := 0
	for p in players:
		if p.dead or p.is_warping():
			continue
		var off := float((i + 1) / 2) * minf(gap, 30.0) * (1.0 if i % 2 == 1 else -1.0)
		p.place(_free_spot(to.position + Vector2(off, -Tuning.FEET_Y - 2.0)), false)
		i += 1
	_checkpoint_pos = to.position
	Sfx.play(&"beam_in", to.position)
	hud.flash(_door_name(to), 1.4, null, Hud.GOOD)


func _door_name(e: Entity) -> String:
	return str(e.call("title")) if e.has_method("title") else ""


## The fast-travel ring over P1 (presentation only).
func _show_hub_ring(p0: Player) -> void:
	var k := clampf(float(_travel_ticks - TRAVEL_SHOW_TICKS) / float(TRAVEL_HOLD_TICKS - TRAVEL_SHOW_TICKS), 0.0, 1.0)
	var show := p0 != null and _travel_dir != 0 and not _travel_spent and _travel_ticks > TRAVEL_SHOW_TICKS
	if not show:
		if _travel_ring != null:
			_travel_ring.visible = false
		return
	if _travel_ring == null:
		_travel_ring = HubTravelRing.new()
		_travel_ring.z_index = 50
		add_child(_travel_ring)
	_travel_ring.visible = true
	_travel_ring.position = p0.position + Vector2(0, -110)
	(_travel_ring as HubTravelRing).set_fill(k, _travel_dir)


class HubTravelRing extends Node2D:
	var fill := 0.0
	var dir := 1

	func set_fill(k: float, d: int) -> void:
		if not is_equal_approx(k, fill) or d != dir:
			fill = k
			dir = d
			queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 26.0, Color(0, 0, 0, 0.45))
		draw_arc(Vector2.ZERO, 22.0, -PI * 0.5, -PI * 0.5 + TAU * fill, 40, Color(0.55, 0.85, 1.0), 6.0, true)
		var pts := PackedVector2Array([Vector2(-7, -9), Vector2(7, 0), Vector2(-7, 9)]) if dir > 0 \
			else PackedVector2Array([Vector2(7, -9), Vector2(-7, 0), Vector2(7, 9)])
		draw_colored_polygon(pts, Color.WHITE)


## The title along the top: the level's, and the named place (hub_place) this screen's player is in.
func _place_title(delta: float) -> void:
	_place_t -= delta
	if _place_t > 0.0 or hud == null or _title_base == "":
		return
	_place_t = 0.25
	var tracked := _tracked_players()
	if tracked.is_empty():
		return
	var at := tracked[0].position
	var best := ""
	var best_area := INF
	for e in entities:
		if e.type == "hub_place" and e.has_method("zone"):
			var r: Rect2 = e.zone()
			if r.has_point(at) and r.get_area() < best_area and e.place_name() != "":
				best_area = r.get_area()
				best = e.place_name()
	if best != _place:
		_place = best
		hud.set_title(_title_base + ("   -   " + best if best != "" else ""))


# 2D hubs: a level's doors into other levels, houses, minigames, islands (hub_door.gd)
# ============================================================================

const HUB_DOORS := ["level_door", "house_door", "minigame_door", "hub_pipe"]


## Played from a 2D hub's door: it goes back there.
func _in_hub() -> bool:
	return not from_editor and not Session.hubs.is_empty()


func find_door(id: String) -> Entity:
	if id.begins_with("from:"):  # (come over a hub pipe: the pipe here that leads back)
		var back := id.substr(5)
		for e in entities:
			if e.type == "hub_pipe" and str(e.prop("to", "")) == back:
				return e
		return null
	for e in entities:
		if e.type in HUB_DOORS and str(e.prop("id", "")) == id:
			return e
	return null


## `p` pressed Up at `door` (on the same tick on every machine online).
func use_door(p: Player, door: Entity) -> void:
	if p.twin_of != null:
		return
	if state != State.PLAYING or section != null or _own == null or _own.is_open(p.slot) or not is_physics_processing():
		return
	if door.type != "house_door" and not (p.slot == Session.lead_slot() or bool(Session.rule("any_start")) or Session.only_bots()):
		Sfx.play(&"ui_back")
		hud.flash("Only P1 can start levels (Game rules: Anyone can start levels)", 1.6)
		return
	if not door.is_open():
		Sfx.play(&"ui_back")
		hud.flash(door.locked_text(), 1.8, null, Hud.BAD)
		return
	if from_editor:
		Sfx.play(&"ui_back")
		hud.flash("Doors lead on in the game itself: save this level and play it (from the lobby or an island)", 2.6)
		return
	Session.fresh_clear = ""  # (the doors it opened have been shown)
	match door.type:
		"level_door", "minigame_door":
			var to: String = door.target()
			if to == "" or not Content.exists(to):
				Sfx.play(&"ui_back")
				hud.flash("This door leads nowhere... yet!" if door.type == "level_door" else "This minigame is coming soon!", 1.6)
				return
			Sfx.play(&"ui_confirm")
			_carry_powers()
			Session.hubs.append({"path": level_key, "door": str(door.prop("id", ""))})
			_go_level(to)
		"house_door":
			_open_house(p, door)
		"hub_pipe":
			var to: String = door.target()
			if to == "" or not Content.exists(to):
				Sfx.play(&"ui_back")
				hud.flash("This pipe leads nowhere... yet!", 1.6)
				return
			Sfx.play(&"dismount")
			_carry_powers()
			if to.contains("/maps/"):  # on to an island: the hubs are behind us
				Session.hubs.clear()
				Session.map_path = to
				Session.map_arrive = ""
				Session.map_return = {}
				_change_scene("res://scenes/map.tscn")
				return
			Session.hub_arrive = "from:" + level_key  # (another hub, over: out of its pipe back here)
			_go_level(to)


func _go_level(path: String) -> void:
	Session.play_path = path
	var idx := Session.LEVELS.find(path)
	if idx >= 0:
		Session.level_index = idx
	_change_scene("res://scenes/world.tscn")


## Through a door the power-ups go along, as they do out of a cleared level.
func _carry_powers() -> void:
	for p in players:
		var carried := p.powers.duplicate()
		if p.star_t > 0.0:
			carried.append("star")
		Session.map_powers[p.slot] = carried + _berries(p)


## Back out of the hub door this level was entered by (false: it wasn't).
func _back_to_hub() -> bool:
	if not _in_hub():
		return false
	var h: Dictionary = Session.hubs.pop_back()
	Session.hub_arrive = str(h.get("door", ""))
	_go_level(str(h.get("path", "")))
	return true


## The islands' houses, in a level: the same little games (MapMenus), for whoever went in - once each per cleared level -
## while everyone else plays on (OwnMenus).
func _open_house(p: Player, door: Entity) -> void:
	var kind := str(door.prop("kind", "items"))
	if kind == "shop":
		Sfx.play(&"ui_confirm")
		_own.open(MapMenus.Shop.new(self, p.slot))
		return
	if not Session.use_house(level_key + "#" + str(door.prop("id", "")), p.slot):
		Sfx.play(&"ui_back")
		hud.flash("Come back after clearing another level!", 1.6)
		return
	Sfx.play(&"ui_confirm")
	var game := MapMenus.house_game(kind, self, p.slot)
	if game != null:
		_own.open(game)
		return
	p.give(HOUSE_POWERS[(p.slot + Session.progress().size()) % HOUSE_POWERS.size()])
	Sfx.play(&"powerup")
	hud.flash("%s got a power-up!" % Session.tag_of(p.slot), 1.8, null, Hud.GOOD)


const HOUSE_POWERS: Array[String] = ["speed", "jump", "triple_jump"]


## The island this level belongs to (a hub's shop sells for its seeds).
func island_index() -> int:
	var w := Session.world_index_of(level_key)
	for h: Dictionary in Session.hubs:
		if w < 0:
			w = Session.world_index_of(str(h.get("path", "")))
	return maxi(w, 0)

## Runs started from the world map go back to it (online too: the host moves everyone).
func _to_map() -> bool:
	return Session.from_map and not from_editor


## What MiniPause asks of its host.
func mini_options() -> Array[String]:
	return _pause_options()


## The power-up wheel's pick (InputFrame.swap): stored power-up `i` becomes `p`'s newest, and the one it takes
## over from goes into storage in its place (Session.swap_stored). From the input: every machine, the same tick.
func wheel_swap(p: Player, i: int) -> bool:
	if p.dead or p.out or minigame != null:
		return false
	var r := Session.swap_stored(p.slot, i, Array(p.powers))
	if r.is_empty():
		return false
	p.powers.erase(str(r[1]))
	p.give(str(r[0]))
	Vfx.spawn("sparkle", p.position + Vector2(0, Tuning.FEET_Y * 0.5))
	return true


func mini_can_open(_p: Player, _kind: String) -> bool:
	return state == State.PLAYING


func mini_has_full_inventory() -> bool:
	return true


func mini_run(slot: int, option: String) -> void:
	if option == "Achievements":  # theirs alone, in their part of the screen (OwnMenus): the level carries on
		_mini.close(slot)
		_own.open(Awards.new(self, slot))
		return
	if lockstep != null:  # online: nothing that stops everyone
		if option == "Controls":
			if _mini.is_local(slot):
				_open_net_controls(slot)
			return
		if option == "Bots":  # (this machine's own page; its changes go to everyone)
			_mini.close(slot)
			if _mini.is_local(slot):
				_net_bots.open(slot)
			return
		if option == "Drop out":
			drop_out(slot)  # (every machine, on the same tick: the menu runs on everyone's input)
			return
		_mini.close_all()
		_pause_run(option)  # (Restart level, Back to...: they move everyone, as ever)
		return
	_mini.close_all()
	_pause(slot)
	_pause_sel = maxi(_pause_options().find(option), 0)
	_pause_run(option)
	_bots_only = _bots_page != null


func mini_needs_confirm(option: String) -> bool:
	return needs_confirm(option)


func mini_full(slot: int, kind: String) -> void:
	if lockstep != null:  # online: the full inventory is theirs alone (OwnMenus); nothing that stops everyone
		if kind == "inv":
			_mini.close(slot)
			_own.open(MapMenus.Inventory.new(self, slot))
		return
	_mini.close_all()
	_pause(slot)
	if kind == "inv":
		_open_inventory(slot)


## The full inventory: the same screen as the world map's (holding Storage in the little one opens it).
func _open_inventory(slot: int, menu: MapMenu = null) -> void:
	_inv_menu = menu if menu != null else MapMenus.Inventory.new(self, slot)
	_inv_view = _inv_menu.make_view()
	hud.hide_panel()
	if _inv_view != null:
		hud.add_child(_inv_view)
		_inv_view.call("refresh")


func _close_inventory() -> void:
	if _inv_view != null:
		_inv_view.queue_free()
	_inv_view = null
	_inv_menu = null


## (MapMenus.Inventory asks its host this: dropping in happens in the lobby and on the map, not mid-level.)
func can_drop_in() -> bool:
	return false


func mini_apply(slot: int) -> void:
	on_cosmetics_changed(slot)


func _pause(by_slot: int, message := "") -> void:
	_mini.close_all()
	state = State.PAUSED
	_pause_by = by_slot
	_pause_sel = 0
	_confirm = ""
	_close_controls()
	get_tree().paused = true
	_draw_pause(message)
	Sfx.play(&"pause")


func _draw_pause(message := "") -> void:
	hud.panel_device = int(_devices.get(_pause_by, -100000))  # (taps on the menu press for whoever paused)
	if _inv_menu != null:
		hud.hide_panel()
		return
	if _bots_page != null:
		hud.hide_panel()
		return
	if _settings_open:
		hud.show_panel(SettingsRows.title(), SettingsRows.lines(_pause_by), _settings_sel)
		return
	if _controls_open and _rebind != null:
		hud.show_panel(_rebind.title(), _rebind.lines(), _rebind.selected_line(), _rebind.note_count())
		return
	var heading := "Paused (%s)" % Session.tag_of(_pause_by) if _pause_by >= 0 else "Paused"
	var lines: Array = _pause_options().map(func(o: String) -> String:
		var shown := o + " (%s)" % Session.tag_of(_pause_by) if o == "Drop out" else o
		return shown + "? Press again to confirm" if o == _confirm else shown)
	if message != "":
		lines.push_front(message)
	hud.show_panel(heading, lines, _pause_sel + (1 if message != "" else 0))


func _pause_menu_input() -> void:
	for p in players:
		if p.input.is_burst() and (_pause_by < 0 or p.slot == _pause_by):  # (a click)
			InputFrame.steps(p.input, func(f: InputFrame) -> bool:
				p.input = f
				if state == State.PAUSED:
					_pause_menu_step()
				return state != State.PAUSED)
			return
	_pause_menu_step()


func _pause_menu_step() -> void:
	for p in players:
		var f := InputFrame.menu_only(p.input, Bindings.is_keyboard(int(_devices.get(p.slot, 0))))
		var allowed := _pause_by < 0 or p.slot == _pause_by
		if not allowed:
			continue
		if _inv_menu != null:
			if _inv_menu.step(f):
				var awards := _inv_menu is Awards
				_close_inventory()
				if awards:  # (a page of the pause menu: back to it)
					_draw_pause(_disconnect_message())
				else:
					_resume()
			elif _inv_view != null:
				_inv_view.call("refresh")
			return
		if _bots_page != null:
			if _bots_page.step(f, 1.0 / 60.0):
				if _bots_page.done or _bots_only:
					_resume()
					return
				_close_bots()
				_draw_pause(_disconnect_message())
			return
		if _settings_open:
			_settings_input(p, f)
			return
		if _controls_open:
			if _rebind == null or _rebind.nav(f):
				_close_controls()
				_draw_pause(_disconnect_message())
			return
		if f.just(InputFrame.PAUSE) or f.just(InputFrame.BACK):
			_resume()
			return
		var dir := signi(roundi(f.move_y))
		var moved: bool = dir != _menu_axis.get(p.slot, 0) and dir != 0
		if moved:
			_pause_sel = wrapi(_pause_sel + dir, 0, _pause_options().size())
			_confirm = ""
			_draw_pause(_disconnect_message())
			Sfx.play(&"ui_move")
		_menu_axis[p.slot] = dir
		if not moved and (f.just(InputFrame.JUMP) or f.just(InputFrame.GRAB)):
			var option := _pause_options()[_pause_sel]
			if needs_confirm(option) and _confirm != option:
				_confirm = option  # first press: ask
				Sfx.play(&"ui_move")
				_draw_pause(_disconnect_message())
				return
			_confirm = ""
			if _pause_sel > 0:
				Sfx.play(&"ui_confirm")
			_pause_run(option)
			return


## What a row of the pause menu does (the big one's, or a little one's).
func _pause_run(option: String) -> void:
	match option:
		"Resume": _resume()
		"Restart level": _change_scene("res://scenes/world.tscn", false)
		"Achievements": _open_inventory(maxi(_pause_by, 0), Awards.new(self, maxi(_pause_by, 0)))
		"Chat":
			var by := int(_devices.get(_pause_by, InputHub.KB_A))
			_resume()
			Chat.open(by)
		"Controls":
			_open_controls()
		"Settings", "Game rules", "Graphics":
			SettingsRows.group = SettingsRows.PAGES[option]
			_settings_open = true
			_settings_sel = 0
			_draw_pause()
		"Bots":
			_open_bots()
		"Drop out":
			var who := _pause_by
			_resume()
			drop_out(who)
		"Back to hub":
			_back_to_hub()
		_: _change_scene(Creator.scene_for("level") if from_editor else ("res://scenes/map.tscn" if _to_map() else "res://scenes/lobby.tscn"))


## Online, the Controls page is this machine's alone: it shows over the game (which carries on), steered
## by the player's own controller, which sends nothing to the others meanwhile (their small menu waits).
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


## The Bots page, the same one the map's pause menu has, over the paused level.
func _open_bots() -> void:
	_bots_only = false
	_bots_page = BotsPage.new(self, _pause_by)
	var layer := CanvasLayer.new()
	layer.layer = hud.layer + 1
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(_bots_page)
	add_child(layer)
	hud.hide_panel()


func _close_bots() -> void:
	_bots_page.get_parent().queue_free()
	_bots_page = null


## Settings submenu (offline only): up/down picks, left/right or jump changes.
func _settings_input(p: Player, f: InputFrame) -> void:
	var dir := signi(roundi(f.move_y))
	var moved: bool = dir != _menu_axis.get(p.slot, 0) and dir != 0
	if moved:
		_settings_sel = wrapi(_settings_sel + dir, 0, SettingsRows.count(_pause_by) + 1)
		Sfx.play(&"ui_move")
		_draw_pause()
	_menu_axis[p.slot] = dir
	var side := signi(roundi(f.move_x))
	var side_edge: bool = side != 0 and side != int(_menu_side.get(p.slot, 0))
	_menu_side[p.slot] = side
	var back := _settings_sel == SettingsRows.count(_pause_by)
	if f.just(InputFrame.BACK) or f.just(InputFrame.PAUSE) or (back and not moved and (f.just(InputFrame.JUMP) or f.just(InputFrame.GRAB))):
		_settings_open = false
		Sfx.play(&"ui_back")
		_draw_pause()
	elif not back and not moved and (side_edge or f.just(InputFrame.JUMP) or f.just(InputFrame.GRAB)):
		if SettingsRows.change(_settings_sel, side if side != 0 else 1, _pause_by):
			var who := _player(_pause_by)
			if who != null:
				who.set_color(Session.color_index_of(_pause_by))
				who.set_hat(Session.hat_of(_pause_by))
				who.team = Session.team_of(_pause_by)
			hud.reset_chips()
		Sfx.play(&"ui_confirm")
		_draw_pause()


## The Controls page: the pausing player's bindings, rebindable (RebindPage).
func _open_controls() -> void:
	_close_controls()
	_rebind = RebindPage.new(RebindPage.device_for(_pause_by))
	add_child(_rebind)
	_rebind.changed.connect(func() -> void: _draw_pause())
	_controls_open = true
	_draw_pause()


func _close_controls() -> void:
	_controls_open = false
	if _rebind != null:
		_rebind.queue_free()
		_rebind = null


func _resume() -> void:
	_settings_open = false
	_close_inventory()
	if _bots_page != null:
		_close_bots()
	_close_controls()
	_confirm = ""
	state = State.PLAYING
	_missing.clear()  # anyone still unplugged just stands still
	get_tree().paused = false
	hud.hide_panel()
	Sfx.play(&"ui_back")


## The level's done: what everyone did and found, on `on` (the level's screen, or its 3D section's).
func _show_results(on: Hud = hud) -> void:
	state = State.RESULTS
	_results_t = Tuning.RESULTS_TIME
	_results_skip = _results_t - 1.0
	hud.set_countdown(0.0)
	var best_before := float((Session.progress().get(level_key, {}) as Dictionary).get("best", 0.0))
	var first_time := level_key != "" and not from_editor and not Session.progress().has(level_key)
	# (a twist's time isn't the level's best)
	Session.complete_level(level_key, medals, rescued, best_before if Session.twist != "" and best_before > 0.0 else elapsed)
	Session.fresh_clear = level_key if first_time else ""
	if first_time and not Session.map_return.is_empty():
		Session.map_return["first"] = true  # (the island shows what it opened: WorldMap._start_unlock)
	var hatched := Session.hatch_seeds() if level_key != "" else []
	var new_stickers: Array[String] = []
	if level_key != "" and not from_editor:  # a sticker for every level cleared (and one for all 3 crowns)
		for got in [Session.award_sticker(), Session.award_sticker("crown_collector") if medals.count(true) == 3 else ""]:
			if got != "":
				new_stickers.append(got)
	if speedrun:
		_speedrun_results(best_before, on)
		return
	Music.stop(0.3)
	Sfx.play(&"clear")
	var world_i := maxi(Session.world_index_of(level_key), 0)
	var pic := func(sheet: String) -> Callable: return func() -> Texture2D: return Hud.sprite_icon(sheet)
	var record := best_before > 0.0 and elapsed < best_before and Session.twist == ""
	var tiles: Array = [{"icon": "clock", "value": Hud.format_time(elapsed), "label": "New best!" if record else "Time", "done": record},
		{"icon": Hud.coin_icon, "value": str(coins), "label": "Coins"}]
	if seeds_total > 0:
		tiles.append({"icon": pic.call(Session.seed_sheet(level_key)), "value": "%d/%d" % [seed_found(), seeds_total], "label": str(Session.SEED_NAMES[world_i]) + "s", "done": seed_found() >= seeds_total})
	if greens_total > 0:
		tiles.append({"icon": pic.call(CoinKinds.GREEN), "value": "%d/%d" % [green_found(), greens_total], "label": "Green coins", "done": green_found() >= greens_total})
	if rescue_total > 0:
		var v := int(rescue_kinds[0]) if not rescue_kinds.is_empty() else 0
		tiles.append({"icon": func() -> Texture2D: return Hud.pet_icon_edged(v), "value": "%d/%d" % [rescued, rescue_total], "label": "Rescued", "done": rescued >= rescue_total})
	if scrolls_total > 0:
		tiles.append({"icon": Art.icon.bind("scroll"), "material": VerseWax.fade(), "value": "%d/%d" % [scrolls_found(), scrolls_total], "label": "Scrolls", "done": scrolls_found() >= scrolls_total})
	var news: Array = []
	if Session.twist != "":
		var badge := "remix_" + Session.twist
		news.append({"icon": func() -> Texture2D: return Collectables._icon(badge), "text": _remix_result()})
	for v: int in hatched:
		news.append({"icon": func() -> Texture2D: return Hud.pet_icon(v), "text": "Your seeds hatched: %s!" % Followers.NAMES[v]})
	for st in new_stickers:
		news.append({"sticker": st, "text": "New sticker: %s! (in the lobby)" % Stickers.name_of(st)})
	on.show_clear({"title": "Course Clear!", "sub": _place_name(), "crowns": medals.duplicate(), "tiles": tiles, "news": news, "rows": ranked(_finish_order), "hold": _results_t,
		"praise": Scripture.praise(), "verse": Scripture.verse_rows(Scripture.short()),
		"next": "Back to the lobby..." if Session.twist != "" else "Back to the editor..." if from_editor else ("Back to the map..." if _to_map() else ("Next level..." if Session.has_next_level() else "All levels clear!"))})
	on.doves()


## What the twist does, on whichever HUD is up: the level's own or its 3D part's.
func _say_twist() -> void:
	var on: Hud = section.get("hud") if is_instance_valid(section) else hud
	if on != null and Session.twist != "":
		on.flash("%s:  %s" % [Remix.name_of(Session.twist), Remix.words_of(Session.twist)], 4.5, Collectables._icon("remix_" + Session.twist), Remix.colour_of(Session.twist))


## Remix mode: the twist's badge for this level, and the coins for it.
func _remix_result() -> String:
	var what := Remix.name_of(Session.twist)
	if Session.twist == "stack" and not stack_goal:
		return "Reach the goal as a stack to earn the \"%s\" badge!" % what
	var fresh := Session.earn_remix(level_key, Session.twist)
	var pay := Remix.BADGE_COINS if fresh else Remix.AGAIN_COINS
	for s: int in human_slots():
		Session.add_coins(s, pay)
	Session.save_economy()
	return "%s: %s  (%d coins each)" % ["New Remix badge" if fresh else "Remixed again", what, pay]


## "3-2  -  Glacier Gardens" (a level that isn't in the game's list: its name).
func _place_name() -> String:
	var i := Session.index_of_path(level_key) if level_key != "" else -1
	return "%s  -  %s" % [Session.level_label(i), level.title] if i >= 0 else level.title


## Everyone in this order, for the results (ClearScreen's rows); `note`: slot -> what's said beside them.
func ranked(order: Array, note := Callable()) -> Array:
	var rows: Array = []
	for i in order.size():
		var p := _player(int(order[i]))
		if p != null:
			rows.append({"place": i + 1, "slot": p.slot, "color": p.color, "name": Session.tag_of(p.slot), "note": str(note.call(p.slot)) if note.is_valid() else ""})
	return rows


## Speedrun mode's results: this level's time against the best (a new best
## saves P1's ghost), and at the end of the world every split and the total.
func _speedrun_results(best_before: float, on: Hud = hud) -> void:
	Music.stop(0.3)
	Sfx.play(&"clear")
	var record := best_before <= 0.0 or elapsed < best_before
	if record:
		GhostRunner.save_points(level_key, _ghost_rec)
	var run: Dictionary = Session.speedrun_run
	if not run.has("splits"):
		run = {"world": Session.world_of_level(Session.level_index), "splits": []}
		Session.speedrun_run = run
	(run.splits as Array).append(["%s  %s" % [Session.level_label(), level.title], elapsed])
	var tiles: Array = [{"icon": "clock", "value": Hud.format_split(elapsed), "label": "NEW RECORD!" if record else "Time", "done": record},
		{"icon": "clock", "value": Hud.format_split(elapsed if record else best_before), "label": "Best"}]
	var notes: Array[String] = []
	var ended := _speedrun_next() < 0
	if ended:  # the world's done: the whole run
		var total := 0.0
		for sp in run.splits:
			notes.append("%s   %s" % [sp[0], Hud.format_split(float(sp[1]))])
			total += float(sp[1])
		var w := int(run.world)
		var best_w := float(Session.speedrun_best.get(w, 0.0))
		var whole := (run.splits as Array).size() == maxi(Session.world_run(w).size(), (Session.WORLDS[w].levels as Array).size())
		var world_record := whole and (best_w <= 0.0 or total < best_w)
		if world_record:
			Session.save_speedrun_best(w, total)
		tiles.append({"icon": "clock", "value": Hud.format_split(total), "label": "NEW WORLD RECORD!" if world_record else "World time", "done": world_record})
		if best_w > 0.0 and not world_record:
			tiles.append({"icon": "clock", "value": Hud.format_split(best_w), "label": "Best world time"})
	on.show_clear({"title": "Speedrun", "sub": _place_name(), "tiles": tiles, "notes": notes, "hold": _results_t,
		"next": "Back to the lobby..." if ended else "Next level..."})


## The next level of this speedrun (-1: the world's finished).
func _speedrun_next() -> int:
	if Session.levels_override.is_empty():  # a world's levels in island order, its 3D levels too (Session.world_run)
		var run := Session.world_run(Session.world_of_level(Session.level_index))
		var at := run.find(Session.level_path())
		if at >= 0:
			return Session.index_of_path(str(run[at + 1])) if at + 1 < run.size() else -1
	var n := Session.level_index + 1
	if n < Session.level_count() and Session.world_of_level(n) == Session.world_of_level(Session.level_index):
		return n
	return -1


func _show_minigame_results() -> void:
	state = State.RESULTS
	_results_t = Tuning.RESULTS_TIME + 2.0
	_results_skip = _results_t - 3.0
	Music.stop(0.3)
	Sfx.play(&"clear")
	hud.show_clear(minigame_results())
	hud.doves()


## The results screen's (ClearScreen): the ranking, who wins the star; and the prizes paid out: once, when it ends
## (the 3D versions show them in their section: MapGame).
func minigame_results() -> Dictionary:
	state = State.RESULTS
	var order := minigame.ranking()
	var win := minigame.winners()
	var out := {"title": minigame.title(), "tone": "party", "sub": "Results", "hold": Tuning.RESULTS_TIME + 2.0,
		"rows": ranked(order, minigame.result_text)}
	if win.is_empty():
		out.praise = "Nobody scored - and God loves you all the same!"
	elif Session.night.is_empty():  # (a Party Night: points, not a star)
		out.news = [{"icon": func() -> Texture2D: return PowerLooks.icon("star"), "text": "%s %s a star for the next level!"
			% [", ".join(win.map(func(s: int) -> String: return Session.tag_of(s))), "takes" if win.size() == 1 else "take"]}]
	if not from_editor:
		Achievements.add("party_games")
		if Session.night.is_empty():
			for s in win:
				Session.queue_power(s, "star")
		if minigame.mode == "battle" and not win.is_empty():
			Achievements.add("battle_wins")
			if players.any(func(pl: Player) -> bool: return pl.is_a_bot()):
				var bot_won := func(s: int) -> bool:
					var pl := _player(s)
					return pl != null and pl.is_a_bot()
				if win.any(bot_won):
					Achievements.add("bot_champs")
				if not win.all(bot_won):
					Achievements.add("bot_battles")
		for pl in players:  # the prize money, into each player's own wallet
			if minigame.mode == "coin_rush":
				Session.add_coins(pl.slot, int(minigame.scores.get(pl.slot, 0.0)))
			elif win.has(pl.slot):
				Session.add_coins(pl.slot, 10)
		Session.save_economy()
	if not Session.night.is_empty() and not from_editor:
		_night_results(out, order, win)
		return out
	out.verse = Scripture.verse_rows(Scripture.short())
	out.next = "Back to the editor..." if from_editor else ("Back to the hub..." if _in_hub() else ("Back to the map..." if _to_map() else "Back to the lobby..."))
	return out


## Party Night: this game's points, how everyone stands, and what's next.
func _night_results(out: Dictionary, order: Array, win: Array) -> void:
	var got := Session.score_night(order, win)
	var games: Array = Session.night.games
	out.sub = "PARTY NIGHT  -  game %d of %d" % [int(Session.night.at) + 1, games.size()]
	out.rows_title = "%s won this one!" % ", ".join(win.map(func(s: int) -> String: return Session.tag_of(s))) if not win.is_empty() else "How everyone stands"
	out.rows = ranked(Session.night_order(), func(s: int) -> String: return "%d points  (+%d)" % [int(Session.night.points.get(s, 0)), int(got.get(s, 0))])
	out.next = "Next game..." if int(Session.night.at) + 1 < games.size() else "And the winner is..."


## The night's last results are read: its podium, on `on_hud` (true: it's up, wait for it). In a level or its 3D part alike.
func open_podium(on_hud: Hud) -> bool:
	if _podium or Session.night.is_empty() or from_editor or int(Session.night.at) + 1 < (Session.night.games as Array).size():
		return false
	_podium = true
	var order := Session.night_order()
	var top := int(Session.night.points.get(order[0], 0))
	var champs := order.filter(func(s: int) -> bool: return int(Session.night.points.get(s, 0)) == top)
	Achievements.add("party_nights")
	if champs.any(func(s: int) -> bool: return human_slots().has(s)):
		Achievements.add("night_wins")
	for s: int in human_slots():
		Session.add_coins(s, 60 if champs.has(s) else 25)
	Session.save_economy()
	on_hud.hide_panel()
	on_hud.add_child(NightPodium.new(order, Session.night.points))
	Sfx.play(&"clear")
	Music.play("title", 0.6)
	return true


func _leave_results() -> void:
	if _back_to_hub():
		return
	if not Session.night.is_empty() and not from_editor:
		if int(Session.night.at) + 1 < (Session.night.games as Array).size():
			Session.night.at = int(Session.night.at) + 1
			Session.play_path = str(Session.night.games[Session.night.at])
			_change_scene("res://scenes/world.tscn")
		else:
			Session.night = {}
			_change_scene("res://scenes/lobby.tscn")
		return
	if Session.twist != "":
		_change_scene("res://scenes/lobby.tscn")
		return
	if _game_over:
		_change_scene("res://scenes/map.tscn" if _to_map() else "res://scenes/lobby.tscn")
	elif from_editor:
		_change_scene(Creator.scene_for("level"))
	elif _to_map():
		_change_scene("res://scenes/map.tscn")
	elif speedrun:
		var n := _speedrun_next()
		if n >= 0:
			Session.level_index = n
			_change_scene("res://scenes/world.tscn")
		else:
			Session.speedrun_run = {}
			_change_scene("res://scenes/lobby.tscn")
	elif Session.play_path != "":
		_change_scene("res://scenes/lobby.tscn")  # a one-off stage from the lobby (Battle): back for another round
	elif Session.has_next_level():
		Session.level_index += 1
		_change_scene("res://scenes/world.tscn")
	else:
		Session.level_index = 0
		_change_scene("res://scenes/lobby.tscn")


func _change_scene(path: String, revive := true) -> void:
	if state == State.RESULTS and not from_editor:
		if path in ["res://scenes/map.tscn", "res://scenes/world.tscn"]:
			for p in players if Session.night.is_empty() else ([] as Array[Player]):
				var carried_powers := p.powers.duplicate()
				if p.star_t > 0.0:
					carried_powers.append("star")
				Session.map_powers[p.slot] = carried_powers + _berries(p)
		if path == "res://scenes/lobby.tscn" or not Session.night.is_empty():  # (Party Night: every game starts even)
			Session.map_powers.clear()
	_save_lives(revive)
	if not from_editor:
		Session.save_economy()  # the coins everyone picked up
	if revive:  # a retry / restart starts over with the parade the level began with
		followers.store_parade()
	if on_leave.is_valid():
		set_physics_process(false)
		on_leave.call(path)
		return
	get_tree().paused = false
	set_physics_process(false)
	if lockstep != null:
		Net.world_finished(path)  # the host moves every machine on; guests wait for it
	else:
		Loading.go(path)


func _player(slot: int) -> Player:
	for p in players:
		if p.slot == slot:
			return p
	return null


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if section != null:
		return
	for slot in _devices:
		if _devices[slot] != device:
			continue
		if connected:
			_hub.prime(device)
		_set_present(slot, connected)


## Online, a slot's own frames carry InputFrame.OFFLINE while its pad is unplugged
## or its machine has left, so every machine marks it missing on the same tick.
## Returns true if that paused the game.
func _net_presence() -> bool:
	var was_playing := state == State.PLAYING
	var changed := false
	for p in players:
		var off := p.input.is_held(InputFrame.OFFLINE)
		if off == _offline.has(p.slot):
			continue
		changed = true
		if off:
			_offline.append(p.slot)
		else:
			_offline.erase(p.slot)
		_set_present(p.slot, not off)
	if changed and state == State.PAUSED and _pause_by < 0:
		_draw_pause(_disconnect_message())  # name everyone who dropped this tick
	return was_playing and state == State.PAUSED


## A slot's controller went away or came back.
func _set_present(slot: int, present: bool) -> void:
	if present:
		_missing.erase(slot)
		if state == State.PAUSED and _pause_by < 0 and _missing.is_empty():
			_resume()
	elif not _missing.has(slot):
		_missing.append(slot)
		if state == State.PLAYING:
			if lockstep != null:  # online nobody stops for it: they stand still, and everyone's told
				hud.flash("%s disconnected" % Session.tag_of(slot), 2.5, null, Hud.BAD)
			else:
				_pause(-1, _disconnect_message())


func _disconnect_message() -> String:
	if _missing.is_empty():
		return ""
	var names := PackedStringArray()
	for s in _missing:
		names.append(Session.tag_of(s))
	if lockstep != null:
		return "%s disconnected - resume without them" % ", ".join(names)
	return "%s controller disconnected - reconnect, or resume without them" % ", ".join(names)


# ============================================================================
# Online
# ============================================================================

## Gameplay state compared across machines every Lockstep.HASH_EVERY ticks:
## players, entities, channels, and the stage's progress.
## An enemy bonked by a roll sits out its tick, wobbling, until the stun wears off.
func _stunned(e: Entity, dt: float) -> bool:
	var en := e as Enemy
	if en == null or en.stun_t <= 0.0:
		return false
	en.stun_t = maxf(en.stun_t - dt, 0.0)
	if en.shove_v != 0.0:  # a spin's (or a roll's) shove: flies away, slowing to a stop, then lies dazed
		en.velocity = Vector2(en.shove_v, 0.0)
		en.move_and_slide()
		var left := maxf(en.shove_t, dt)  # (slowing evenly to a stop over the shove's time)
		en.shove_v = 0.0 if en.stun_t <= 0.0 or en.is_on_wall() or en.shove_t <= 0.0 \
			else move_toward(en.shove_v, 0.0, absf(en.shove_v) / left * dt)
		en.shove_t = maxf(en.shove_t - dt, 0.0)
	if en.sprite != null:
		en.sprite.rotation = DetMath.sin(en.stun_t * 28.0) * 0.18 if en.stun_t > 0.0 else 0.0
		# (presentation) a hard shove lifts it off its feet in a little arc as it flies back
		var fly := absf(en.shove_v) / Tuning.SPIN_SHOVE_SPEED
		en.sprite.position.y = -minf(fly, 2.0) * 14.0 * DetMath.sin(minf(en.shove_t * 6.0, PI)) if en.shove_v != 0.0 else 0.0
	return en.stun_t > 0.0


func state_values() -> PackedFloat64Array:
	var v := PackedFloat64Array([tick_count, state, _checkpoint_pos.x, _finish_order.size(), _countdown,
		_results_t, elapsed, entities.size(), _popped, cams.size(),
		coins, rescued, _ch_now.size(), room.position.x, _warp_t, coin_meter, _wipe_t, int(_game_over), boss_intro,
		int(medals[0]) | int(medals[1]) << 1 | int(medals[2]) << 2, seeds_run, greens_run, scrolls_run])  # (what a 3D section found counts too)
	for peer: int in _cam_order():
		var c: StageCamera = cams[peer]
		v.append_array(PackedFloat64Array([peer, c.position.x, c.position.y, c.zoom.x]))
	if _own != null:
		v.append_array(_own.state())  # (who has their own full inventory open, online)
	if digs != null:
		v.append_array(digs.state_values())
	for s in pvp_kos:
		v.append_array(PackedFloat64Array([s, pvp_kos[s]]))
	if minigame != null:
		minigame.state_values(v)
	for p in players:
		v.append_array(PackedFloat64Array([p.slot, p.position.x, p.position.y, p.velocity.x, p.velocity.y,
			p.mode, p.mode_t, p.facing, p.carrier.slot if p.carrier != null else -1,
			p.carried.slot if p.carried != null else -1, int(p.grounded), p.jumps_used,
			int(p.finished), ",".join(p.powers).hash(), p.star_t, p.invuln, p.spin_t, int(p.dead), p.dead_t, p.warp, p.warp_t, int(p.warp_portal) + p.warp_up * 2 + p.warp_tall * 128, int(p.up_now) | int(p.up_stand) << 1,
			p.jump_chain, p.chain_t, p.flip_t, p.lives, int(p.bubble), p.bubble_t, int(p.out), p.stomp_chain,
			p.pound, p.pound_t, p.dizzy_t, p.mount.hash(), p.flutter_t, int(p.ladder), p.wind, int(p.air_roll), p.pound_tick, p.sync_tick,
			p.power_cd, p.dash_t, int(p.dashed), p.last_ground.x, p.last_ground.y, p.paddle_t,
			p.knock_t, p.last_hit_by, p.last_hit_t, p.wall_dir, p.wall_side, p.wall_t, p.wall_lock, p.kicked_side, p.jet_fuel, int(p.jet_on),
			p.roll_jump_t, p.pound_land_t, int(p.pound_run), int(p.pound_jump_armed), p.bonk_t, p.spin_age, int(p.spin_hold), int(p.stun_on_land),
			p.stack_sync, p.busy_t * 2 + int(p.busy_on), p.sync_wait[0] + p.sync_wait[2] * 16 + int(p.sync_roll) * 256, p.luck_n, p.skill_n[0], p.skill_n[1], p.skill_n[2], p.skill_n[3], p.guard_t]))
	for e in entities:
		e.snapshot(v)
	for t in twins:
		v.append_array(PackedFloat64Array([t.twin_id, t.twin_of.slot, t.position.x, t.position.y, t.velocity.x, t.velocity.y,
			t.mode, t.facing, int(t.grounded), t.jumps_used, int(t.dead), int(t.twin_away), t.offscreen_t, t.invuln, t.spin_t]))
	level.state_values(v)
	return v


func _on_desync(tick: int) -> void:
	hud.flash("Out of sync (tick %d)! Back to the lobby and start again" % tick, 4.0, null, Hud.BAD)
