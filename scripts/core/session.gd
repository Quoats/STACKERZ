extends Node

## Autoload "Session": who is playing, which level is next, saved progress.

const WORLDS := [
	{"name": "Sunny Meadows", "key": "meadow", "levels": [
		"res://levels/w1_1.json", "res://levels/w1_2.json", "res://levels/w1_3.json", "res://levels/w1_4.json"]},
	{"name": "Frost Peaks", "key": "frost", "levels": [
		"res://levels/w2_1.json", "res://levels/w2_2.json", "res://levels/w2_3.json", "res://levels/w2_4.json"]},
	{"name": "Spooky Hollow", "key": "spooky", "levels": [
		"res://levels/w3_1.json", "res://levels/w3_2.json", "res://levels/w3_3.json", "res://levels/w3_4.json",
		"res://levels/w3_5.json", "res://levels/w3_6.json", "res://levels/w3_7.json", "res://levels/w3_8.json"]},
	# maps/dev_world.json is the user's own map, so this world's map has its own name
	{"name": "Dragon's Roost", "map": "res://maps/dragon_roost.json", "levels": [
		"res://levels/roost_1.json", "res://levels/roost_2.json", "res://levels/roost_3.json", "res://levels/roost_4.json"]},
	{"name": "Wild West", "map": "res://maps/wild_west.json", "key": "west", "levels": [
		"res://levels/w5_1.json", "res://levels/w5_2.json", "res://levels/w5_3.json", "res://levels/w5_4.json"]},
	{"name": "Pirate Cove", "map": "res://maps/pirate_cove.json", "key": "pirate", "levels": [
		"res://levels/w6_1.json", "res://levels/w6_2.json", "res://levels/w6_3.json", "res://levels/w6_4.json"]},
	{"name": "Sunscorch Desert", "map": "res://maps/sunscorch_desert.json", "key": "desert", "levels": [
		"res://levels/w7_1.json", "res://levels/w7_2.json", "res://levels/w7_3.json", "res://levels/w7_4.json"]},
	{"name": "Planet Zorb", "map": "res://maps/planet_zorb.json", "key": "alien", "levels": [
		"res://levels/w8_1.json", "res://levels/w8_2.json", "res://levels/w8_3.json", "res://levels/w8_4.json"]},
]
## Island nodes renamed on 2026-11-27 (tools/renumber_islands.py: each island's levels numbered in order, 3D
## ones too): a map spot saved before then (last_spot without "v": 2) is moved to its node's new name.
const NODE_RENAMES := {
	"res://maps/world_1.json": {"1-4 3D": "1-5", "1-5": "1-6", "1-5 3D": "1-7"},
	"res://maps/world_2.json": {"2-4 3D": "2-5", "2-5": "2-6"},
	"res://maps/world_3.json": {"3-4 3D": "3-5", "3-5": "3-6", "3-6": "3-7", "3-7": "3-8", "3-8": "3-9", "3-8 3D": "3-10"},
	"res://maps/dragon_roost.json": {"4-4 3D": "4-5"},
	"res://maps/wild_west.json": {"5-4 3D": "5-5", "5-5": "5-6"},
	"res://maps/pirate_cove.json": {"6-4 3D": "6-5", "6-5": "6-6"},
	"res://maps/sunscorch_desert.json": {"7-4 3D": "7-5", "7-5": "7-6"},
	"res://maps/planet_zorb.json": {"8-4 3D": "8-5", "8-5": "8-6"},
}
## ...and again on 2026-12-16 (renumber_islands.py --courses: each island's 3D course got its own spot after X-2,
## once right beside it): a spot saved before then (no "v": 3) is moved on from its 2026-11-27 name.
const NODE_RENAMES_3 := {
	"res://maps/world_1.json": {"1-2 3D": "1-3", "1-3": "1-4", "1-4": "1-5", "1-5": "1-6", "1-6": "1-7", "1-7": "1-8"},
	"res://maps/world_2.json": {"2-2 3D": "2-3", "2-3": "2-4", "2-4": "2-5", "2-5": "2-6", "2-6": "2-7"},
	"res://maps/world_3.json": {"3-2 3D": "3-3", "3-3": "3-4", "3-4": "3-5", "3-5": "3-6", "3-6": "3-7", "3-7": "3-8", "3-8": "3-9", "3-9": "3-10", "3-10": "3-11"},
	"res://maps/dragon_roost.json": {"4-2 3D": "4-3", "4-3": "4-4", "4-4": "4-5", "4-5": "4-6"},
	"res://maps/wild_west.json": {"5-2 3D": "5-3", "5-3": "5-4", "5-4": "5-5", "5-5": "5-6", "5-6": "5-7"},
	"res://maps/pirate_cove.json": {"6-2 3D": "6-3", "6-3": "6-4", "6-4": "6-5", "6-5": "6-6", "6-6": "6-7"},
	"res://maps/sunscorch_desert.json": {"7-2 3D": "7-3", "7-3": "7-4", "7-4": "7-5", "7-5": "7-6", "7-6": "7-7"},
	"res://maps/planet_zorb.json": {"8-2 3D": "8-3", "8-3": "8-4", "8-4": "8-5", "8-5": "8-6", "8-6": "8-7"},
}
const LEVELS: Array[String] = [
	"res://levels/w1_1.json", "res://levels/w1_2.json", "res://levels/w1_3.json", "res://levels/w1_4.json",
	"res://levels/w2_1.json", "res://levels/w2_2.json", "res://levels/w2_3.json", "res://levels/w2_4.json",
	"res://levels/w3_1.json", "res://levels/w3_2.json", "res://levels/w3_3.json", "res://levels/w3_4.json",
	"res://levels/w3_5.json", "res://levels/w3_6.json", "res://levels/w3_7.json", "res://levels/w3_8.json",
	"res://levels/roost_1.json", "res://levels/roost_2.json", "res://levels/roost_3.json", "res://levels/roost_4.json",
	"res://levels/w5_1.json", "res://levels/w5_2.json", "res://levels/w5_3.json", "res://levels/w5_4.json",
	"res://levels/w6_1.json", "res://levels/w6_2.json", "res://levels/w6_3.json", "res://levels/w6_4.json",
	"res://levels/w7_1.json", "res://levels/w7_2.json", "res://levels/w7_3.json", "res://levels/w7_4.json",
	"res://levels/w8_1.json", "res://levels/w8_2.json", "res://levels/w8_3.json", "res://levels/w8_4.json",
]
## Saves: three slots of progress (levels, medals, coins, what you own, achievements),
## one file each, and the settings shared by all of them (the slot last played too).
## Before slots there was one file, progress.cfg: its settings carry over, and its
## progress becomes slot 1 the first time (Session._adopt_legacy).
const SLOTS := 4
## The last slot is DEV: a 100% save for playtesting (every level, crown, seed, sprout, hat, costume,
## trail, sticker and achievement), filled in each time it loads, so it can't be cleared or lost.
const DEV_SLOT := 4
const SETTINGS_PATH := "user://settings.cfg"
const LEGACY_PATH := "user://progress.cfg"
var save_slot := 1
var lobby_front := false  # the lobby scene opens on its main menu (from the title, or back from the editors)
var save_path := "user://save_1.cfg"


static func slot_path(n: int) -> String:
	return "user://save_%d.cfg" % n
## The secret level: its node on the map opens once every campaign medal is found.
const SECRET_LEVEL := "res://levels/secret_vault.json"
## Every minigame the lobby offers (after the Battle arenas).
const MINIGAMES: Array[String] = ["res://levels/minigames/potato.json", "res://levels/minigames/waves.json",
	"res://levels/minigames/laser_tag.json", "res://levels/minigames/rugby.json",
	"res://levels/minigames/dodgeball.json", "res://levels/minigames/lava.json", "res://levels/minigames/coin_rush.json",
	"res://levels/minigames/king_of_the_hill.json", "res://levels/minigames/survival.json",
	"res://levels/minigames/crumble.json", "res://levels/minigames/paint.json", "res://levels/minigames/paint_walls.json",
	"res://levels/minigames/paint_blocks.json", "res://levels/minigames/paint_bounce.json"]  # (a game's maps together, last)
## Battle mode's arenas (tools/build_battle.py); the lobby's P1 picks one (or the campaign).
const BATTLE_ARENAS: Array[String] = ["res://levels/minigames/battle_meadow.json",
	"res://levels/minigames/battle_castle.json", "res://levels/minigames/battle_zorb.json"]
const COLOR_NAMES: Array[String] = ["Red", "Green", "Blue", "Yellow", "Orange", "Black",
	"White", "Purple", "Cyan", "Pink", "Brown", "Lime", "Teal", "Gold", "Maroon", "Navy", "Olive", "Magenta",
	"Silver", "Bronze", "Rose Gold", "Peach", "Mint", "Lavender"]
const COLORS: Array[Color] = [
	Color(1.0, 0.0, 0.0),         # 00 Red
	Color(0.05, 0.42, 0.1),       # 01 Green  - evergreen
	Color(0.44, 0.63, 0.97),      # 02 Blue   - cornflower
	Color(1.0, 0.95, 0.12),       # 03 Yellow - clean lemon
	Color(1.0, 0.45, 0.0),        # 04 Orange
	Color(0.25, 0.25, 0.25),      # 05 Black
	Color(0.97, 0.97, 0.97),      # 06 White
	Color(0.55, 0.1, 1.0),        # 07 Purple
	Color(0.0, 1.0, 0.95),        # 08 Cyan   - bright
	Color(1.0, 0.55, 0.78),       # 09 Pink   - vivid
	Color(0.45, 0.25, 0.1),       # 10 Brown
	Color(0.75, 1.0, 0.0),        # 11 Lime   - neon
	Color(0.18, 0.58, 0.52),      # 12 Teal   - muted blue-green
	Color(0.95, 0.68, 0.1),       # 13 Gold   - deep amber metal (tools/make_figures.py GOLD_RAMP)
	Color(0.42, 0.04, 0.1),       # 14 Maroon - burgundy
	Color(0.06, 0.06, 0.42),      # 15 Navy   - dark
	Color(0.38, 0.48, 0.08),      # 16 Olive  - dirty green
	Color(1.0, 0.0, 0.65),        # 17 Magenta
	Color(0.76, 0.78, 0.84),      # 18 Silver    - chrome
	Color(0.64, 0.36, 0.16),      # 19 Bronze
	Color(0.84, 0.52, 0.66),      # 20 Rose Gold - purply pink
	Color(1.0, 0.76, 0.56),       # 21 Peach
	Color(0.5, 0.95, 0.68),       # 22 Mint
	Color(0.7, 0.6, 1.0),         # 23 Lavender
]
## The metal colours: shaded like metal (metallic 1) and glinting in play.
const METAL_COLORS: Array[int] = [13, 18, 19, 20]
const PAINT_ROUGHNESS := 0.7
const METAL_ROUGHNESS := 0.3
const MAX_PLAYERS := 24   # (so every one of them can have a colour of their own: COLORS)

## A player's colour index picks a look: {color, metallic, roughness, emissive,
## name} (SpriteLibrary shades the figure with it). 0..COLORS.size()-1 are the
## presets above; players' own looks from the look editor sit after them, one
## index per lobby entry (Net hands them out and syncs them).
signal look_changed(index: int)
## A setting changed (set_setting): scenes that show it apply it there and then (models, 3D hats, art...).
signal setting_changed(key: String)
var custom_looks: Dictionary = {}  # index -> look
## The 3D player models were too slow on this machine (RigModel.watch): sprites until the setting changes.
var rig_fallback := false
var _preset_looks: Array[Dictionary] = []

## Joined players in slot order: {slot: int, device: int, color: int}
var roster: Array[Dictionary] = []
var level_index := 0
var unlocked := 1
var memory_test := false  # (see remembered_player)
var mouse_look := false  # something has the mouse captured to look around on purpose
var persist := true:  # tests turn this off so they never touch the save file
	set(v):
		persist = v
		if not v and save_slot == DEV_SLOT:  # (...and they play slot 1, never this machine's DEV save)
			save_slot = 1
			save_path = slot_path(1)
			load_progress()
			Achievements.reload()
## Tests point the level list (and the world map) somewhere else.
var levels_override: Array[String] = []
## The lobby's party pick: -1 the campaign, otherwise PARTY_LEVELS[party] (a Battle arena or a minigame).
var party := -1
## Speedrun mode (the lobby's mode after the campaign): a world straight through, no map,
## the clock from your first input, splits, personal bests and a ghost of your best run.
var speedrun := false
## Race mode (the lobby's mode after Speedrun): any campaign level (picked in the lobby, locked or
## not) as a race to its goal. Places score 10 / 7 / 5 / 3; the winner takes a star.
var race := false
## Remix mode: a cleared level again with a twist (Remix.LIST). `remix` is the lobby's mode, `remix_pick` the twist it's set to,
## `twist` the one in play this round ("" none), `remixes` the badges earned on this save: level -> bits.
var remix := false
var remix_pick := "moon"
var twist := ""
var remixes: Dictionary = {}
## Party Night: a run of party games picked at random, points for each, and a trophy at the end. `party_night` is the lobby's mode;
## `night` the run in play ({} none): {games: [paths], at, points: {slot: n}}.
var party_night := false
var night_kind := "mix"      # "2d", "3d" or "mix"
var night_rounds := 5
var night: Dictionary = {}
const NIGHT_KINDS: Array[String] = ["mix", "2d", "3d"]
const NIGHT_KIND_NAMES := {"mix": "2D and 3D games", "2d": "2D games", "3d": "3D games"}
const NIGHT_ROUNDS: Array[int] = [3, 5, 8]
const NIGHT_POINTS: Array[int] = [5, 3, 2]   # first, second, third; everybody else gets 1 for playing
## The run in progress: {"world": index, "splits": [[label, seconds], ...]}.
var speedrun_run: Dictionary = {}
## Best whole-world times: world index -> seconds (saved).
var speedrun_best: Dictionary = {}
var map_override := ""
## Set by the level editor to playtest the level it has open.
var editor_level: Dictionary = {}
var editor_path := ""
## level path -> {"medals": bitmask, "rescued": int, "best": seconds}
var stats: Dictionary = {}
## Online guests play the host's game: the host's stats, sent with each round,
## decide what's unlocked on the map (a guest's own stats stay its save).
var host_stats = null
## Player options, saved with progress. Volumes are 0..1.
const DEFAULT_SETTINGS := {"volume": 1.0, "music": 0.7, "sfx": 0.9, "ambience": 0.8, "shake": true, "chat_bubbles": true, "read_aloud": true, "lighting": true, "fullscreen": false, "allow_portrait": false,
	"editor_scale": 1.0, "editor_left_w": 300.0, "editor_right_w": 350.0, "editor_contrast": false,
	"world_editor_edit3d": true, "world_editor_view": 2, "join_code": "", "names": {}, "cloud_code": "", "_styles_migrated": false, "_art3d": false, "lives": true, "rumble": true, "host_port": 7777, "join_ip": "127.0.0.1", "join_port": 7777,
	"mode_3d": false, "pvp": false, "teams": false, "team_stack": false, "player_collision": true, "models": "auto", "art_style": "3d", "coin_drop": false,
	"idle_dances": true, "any_start": true, "spin_kills": false, "enemies_follow": false, "offscreen_ko": false, "infinite_lives": false, "anti_grav": true, "experimental": false, "stick_pound": false, "stick_jump": false, "touch_controls": "auto", "touch_size": "t_100", "touch_alpha": 0.5, "hats_3d": true, "quality": "high", "performance": false, "shadows": true,
	"players_style": "3d", "hats_style": "3d", "pets_style": "3d", "enemies_style": "3d", "items_style": "3d", "hud_style": "3d", "cam_zoom": 0.0, "ui_size": "ui_auto", "render_scale": "res_auto", "double_tap_sprint": false, "wii_tilt": true, "cam_p1": true, "cam_p2": false, "cam_p3": false, "cam_p4": false,
	"separate_keyboards": false, "main_keyboard": "", "mouse_links": {}, "phone_defaults": false, "auto_update": true,
	"players": {}, "wear": {}, "bot_presets": [], "bot_list": true}
## Settings that change the game itself, not just this machine: online, the host's decide (host_rules).
const RULES: Array[String] = ["lives", "pvp", "teams", "team_stack", "player_collision", "coin_drop", "spin_kills", "enemies_follow", "any_start",
	"offscreen_ko", "infinite_lives", "mode_3d", "anti_grav", "experimental"]
## Teams (the "teams" rule): name, colour. Team 0 is nobody's, so it's against everyone.
const TEAMS := [["No team", Color(0.8, 0.82, 0.88)], ["Red", Color(0.95, 0.27, 0.27)], ["Blue", Color(0.3, 0.55, 1.0)],
	["Green", Color(0.3, 0.85, 0.4)], ["Yellow", Color(1.0, 0.85, 0.25)],
	["Orange", Color(1.0, 0.52, 0.1)], ["Purple", Color(0.45, 0.1, 0.85)], ["Pink", Color(1.0, 0.55, 0.75)],
	["Cyan", Color(0.25, 0.92, 0.95)], ["Black", Color(0.05, 0.05, 0.07)], ["White", Color(1.0, 1.0, 1.0)]]
var settings: Dictionary = DEFAULT_SETTINGS.duplicate()
## World map state. map_path: which map to show; map_return: {map, node} to come
## back to after a level; map_arrive: map we warped from (spawn at its pipe).
var map_path := "res://maps/world_1.json"
var map_return: Dictionary = {}
var fresh_clear := ""   # the level just cleared for the first time: a 2D hub's doors it opened show their colour coming back
var map_arrive := ""
var map_stacks: Array = []  # ...and who went down it on whose head (StackSync.chains): they come out still stacked
var from_map := false
## The World Editor's open map while the editor is away (playing it, or editing
## one of its levels): {"map": map dict, "path": file or "", "dirty": bool}.
var world_edit: Dictionary = {}
## "Play this map": the map scene shows world_edit's map and its pause menu
## goes back to the World Editor. map_unlock_all opens every node.
var map_test := false
var map_unlock_all := false
## A level file for the level editor to open next (the World Editor's "Edit level").
var editor_open := ""
## The level editor's open level while the World Editor makes one of its portals' 3D sections
## ({"level", "path", "dirty"}), and the section file for the World Editor to open.
var editor_stash: Dictionary = {}
var world_open := ""
## A level's 3D section open in the Island Editor: {"level": its whole dict, "path", "dirty", "id"}.
var section_edit: Dictionary = {}
## A level launched from the map (or a minigame); "" = LEVELS[level_index].
var play_path := ""
## 2D hubs (hub_door.gd): the hub levels the group came through to get to this level, newest last
## ({"path", "door"}). A level entered from one goes back to it (out of its door, `hub_arrive`).
var hubs: Array = []
var hub_arrive := ""
## slot -> power-up kind each player starts their next level with.
var next_powers: Dictionary = {}
## slot -> power-ups carried through level/map transitions and into the next level.
var map_powers: Dictionary = {}
## Map coins / ? blocks already taken (this session), and item-house use.
var map_taken: Dictionary = {}
var map_spawn_cell := Vector2i(-1, -1)  # World Editor's "play from here" (x < 0: the usual place)
var house_used: Dictionary = {}
var coin_bank := 0
## Lives (NSMBW rules, the "lives" setting): slot -> lives left, carried from
## level to level; a slot missing here has Tuning.START_LIVES. coin_meter counts
## coins toward the next team 1-up. retry: {"key", "x", "y"} restarts that level
## at a checkpoint after the whole team went down. Online, the host's values
## (and its game rules, host_rules) come with every round.
var lives: Dictionary = {}
var coin_meter := 0
## Rescued sprouts following each player from level to level: slot -> [variant].
var parade: Dictionary = {}
var retry: Dictionary = {}
## Where the group last was on a world map ({"map", "node"}), saved: the lobby
## starts on that world and the map puts everyone back at that node.
var last_spot: Dictionary = {}
## World maps whose arrival cutscene has played (map path -> true), saved.
var seen_maps: Dictionary = {}
var skip_intros := false  # (tests)
var host_rules = null  # online guests: the host's RULES for this round ({rule: value}); null otherwise
var round_rules = null  # online host: the RULES this round started with - a change in Game rules waits for the next round


func _ready() -> void:
	HitchLog.mark("session starts")
	if _relaunch_for_raw_input():
		return
	if OS.has_feature("web"):
		_web_start.call_deferred()
	_adopt_old_save()
	_adopt_legacy()
	var sc := ConfigFile.new()
	if load_cfg(sc, SETTINGS_PATH) == OK:
		var saved: Dictionary = sc.get_value("settings", "values", {})
		for k in saved:
			if DEFAULT_SETTINGS.has(k):
				settings[k] = saved[k]
		save_slot = clampi(int(sc.get_value("saves", "slot", 1)), 1, SLOTS)
	_phone_defaults()
	save_path = slot_path(save_slot)
	load_progress()
	add_child(TouchPad.new())  # (the on-screen controls: shown on a phone, or once the screen's touched)
	apply_settings.call_deferred()
	WiimoteBridge.start_helper()
	WiiWeb.install()  # (the browser build: Wii Remotes over WebHID)


## What looks and runs best on a phone, set once the first time the game finds itself on one
## (after that it's the player's to change): the camera a little closer (a small screen), the 3D
## world drawn sharp, and the 3D player models and hats. The UI size stays on Auto, which picks
## the biggest that suits that phone's screen.
const PHONE_DEFAULTS := {"cam_zoom": 0.3, "render_scale": "res_100", "models": "3d", "hats_style": "3d"}


## Older saves: the 3D hats switch became the hats' style.
func _migrate_styles() -> void:
	if not bool(settings.get("hats_3d", true)) and not bool(settings.get("_styles_migrated", false)):
		settings["hats_style"] = "ink"
	settings["_styles_migrated"] = true
	if str(settings.get("quality", "")) == "high" and str(settings.get("art_style", "")) == "ink" and not bool(settings.get("_art3d", false)):
		settings["art_style"] = "3d"  # (High now sets Everything else to 3D too: ink still for whatever has no 3D yet)
	settings["_art3d"] = true


func _phone_defaults() -> void:
	_migrate_styles()
	if lite_web():  # (the page restarted after the graphics ran out: lighter from now on, still the player's to change)
		for k in LITE_SETTINGS:
			settings[k] = LITE_SETTINGS[k]
		JavaScriptBridge.eval("try { localStorage.removeItem('stackerz_lite'); } catch (e) {}", true)
		save_settings.call_deferred()
	if bool(settings.get("phone_defaults", false)) or not phone_web():
		return
	for k in PHONE_DEFAULTS:
		settings[k] = PHONE_DEFAULTS[k]
	settings["phone_defaults"] = true
	save_settings.call_deferred()


## A save's text holds nothing but plain values. Godot's config files can also spell out objects and scripts, made as
## the file is read: a save someone sent you, or one fetched with a save code, could run code of its own. The game never
## saves any, so a file with one isn't read.
static func safe_text(text: String) -> bool:
	if _strings == null:
		_strings = RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\[\\s\\S])*\"")
		_objects = RegEx.create_from_string("\\b(Object|Resource|SubResource|ExtResource)\\b")
	return _objects.search(_strings.sub(text, "\"\"", true)) == null


static var _strings: RegEx
static var _objects: RegEx


## ConfigFile.load, for a save: refused if it isn't plain values (safe_text).
static func load_cfg(cfg: ConfigFile, path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var text := FileAccess.get_file_as_string(path)
	if text == "" and FileAccess.get_open_error() != OK:
		return FileAccess.get_open_error()
	if not safe_text(text):
		push_warning("%s isn't a plain save: not read" % path.get_file())
		return ERR_FILE_CORRUPT
	return cfg.parse(text)


## Something another machine sent, as plain values of a sensible size: numbers, words, colours, and short lists and
## dictionaries of them. Anything else is left out (null).
static func plain(v: Variant, depth := 0) -> Variant:
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_COLOR:
			return v
		TYPE_FLOAT:
			return v if is_finite(v) else 0.0
		TYPE_STRING, TYPE_STRING_NAME:
			return str(v).left(200)
		TYPE_ARRAY:
			var out: Array = []
			if depth < 4:
				for x: Variant in (v as Array).slice(0, 1000):
					out.append(plain(x, depth + 1))
			return out
		TYPE_DICTIONARY:
			var out := {}
			if depth < 4:
				for k: Variant in v:
					if out.size() >= 300:
						break
					if typeof(k) in [TYPE_INT, TYPE_STRING, TYPE_STRING_NAME]:
						out[k if k is int else str(k).left(64)] = plain(v[k], depth + 1)
			return out
	return null


## Players' power-ups from another machine ({slot: [kinds]}): real slots and real kinds only, no more than fit.
static func clean_powers(d: Dictionary) -> Dictionary:
	var kinds: Array = load("res://scripts/entities/pickups.gd").POWER_KINDS
	var out := {}
	for k: Variant in d:
		if not k is int or k < 0 or k >= MAX_PLAYERS:
			continue
		if d[k] is Array:
			out[k] = (d[k] as Array).filter(func(x: Variant) -> bool: return x is String and x in kinds).slice(0, STORAGE_MAX)
		elif d[k] is String and d[k] in kinds:
			out[k] = d[k]
	return out


## What a player owns, from another machine: the lists and picks it can hold, each of the right kind.
static func clean_owned(d: Dictionary) -> Dictionary:
	var p: Dictionary = plain(d)
	for k: String in ["hats", "trails", "costumes", "favs", "pets", "pets_on"]:
		if p.has(k) and not p[k] is Array:
			p.erase(k)
	for k: String in ["trail", "costume"]:
		if p.has(k) and not p[k] is String:
			p.erase(k)
	for k: String in ["pets", "pets_on"]:
		if p.has(k):
			p[k] = (p[k] as Array).filter(func(x: Variant) -> bool: return x is int or x is float)
	PetGrowth.clean(p)
	return p


## The slot's file into `cfg`, before changing a part of it: true if it read (or there's no file yet). False:
## it's there but won't read (locked by something, half written) - don't write it, or the rest of the save is gone.
func open_save(cfg: ConfigFile) -> bool:
	return load_cfg(cfg, save_path) == OK or not FileAccess.file_exists(save_path)


## `cfg` over the slot's file safely: written beside it first, then swapped in, so a crash mid-write leaves the
## old save, never half of one.
func write_save(cfg: ConfigFile) -> void:
	var tmp := save_path + ".tmp"
	if cfg.save(tmp) != OK:
		return
	if DirAccess.rename_absolute(tmp, save_path) != OK:
		cfg.save(save_path)
		DirAccess.remove_absolute(tmp)


## Puts this slot's progress in place of whatever was loaded (everything at its
## fresh-game start when the slot is empty).
func load_progress() -> void:
	unlocked = 1
	stats = {}
	greens = {}
	faith = {}
	coin_bank = 0
	wallets = {}
	storage = {}
	owned = {}
	last_spot = {}
	seen_maps = {}
	speedrun_best = {}
	lives = {}
	parade = {}
	next_powers = {}
	map_powers = {}
	seeds_hatched = 0
	seed_finds = {}
	seed_pets = []
	stickers = []
	stickers_hidden = []
	sticker_spots = {}
	remixes = {}
	var cfg := ConfigFile.new()
	if load_cfg(cfg, save_path) == OK:
		unlocked = clampi(int(cfg.get_value("progress", "unlocked", 1)), 1, LEVELS.size())
		stats = cfg.get_value("progress", "stats", {})
		greens = cfg.get_value("progress", "greens", {})
		faith = cfg.get_value("progress", "faith", {})
		remixes = cfg.get_value("progress", "remixes", {})
		coin_bank = int(cfg.get_value("progress", "bank", 0))
		wallets = cfg.get_value("economy", "wallets", {})
		storage = cfg.get_value("economy", "storage", {})
		owned = cfg.get_value("economy", "owned", {})
		if wallets.is_empty() and coin_bank > 0:  # the old shared bank goes to P1
			wallets[0] = coin_bank
		last_spot = cfg.get_value("progress", "last_spot", {})
		if not last_spot.is_empty() and int(last_spot.get("v", 1)) < 3:  # (saved before the islands were renumbered)
			var spot_map := str(last_spot.get("map", ""))
			var spot := str(last_spot.get("node", "start"))
			if int(last_spot.get("v", 1)) < 2:
				spot = str(NODE_RENAMES.get(spot_map, {}).get(spot, spot))
			spot = str(NODE_RENAMES_3.get(spot_map, {}).get(spot, spot))
			last_spot = {"map": spot_map, "v": 3, "node": spot}
		seen_maps = cfg.get_value("progress", "seen_maps", {})
		speedrun_best = cfg.get_value("progress", "speedrun_best", {})
		# (a save from when seeds came back every run starts this hunt afresh; its pets are its own for good)
		seeds_hatched = int(cfg.get_value("progress", "seed_hatches", 0))
		seed_finds = cfg.get_value("progress", "seed_finds", {})
		seed_pets = cfg.get_value("progress", "seed_pets", [])
		stickers = cfg.get_value("progress", "stickers", [])
		stickers_hidden = cfg.get_value("progress", "stickers_hidden", [])
		sticker_spots = cfg.get_value("progress", "sticker_spots", {})
	if save_slot == DEV_SLOT:
		_dev_fill()


## The DEV slot: everything there is, on top of whatever was played on it (what's worn stays).
func _dev_fill() -> void:
	unlocked = LEVELS.size()
	var keys: Array = LEVELS.duplicate()
	keys.append(SECRET_LEVEL)
	for w in WORLDS.size():  # (and every level the islands lead to: the 3D ones, bonus levels, whatever's been added)
		var path := str(WORLDS[w].get("map", "res://maps/world_%d.json" % (w + 1)))
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		if d is Dictionary:
			for n: Variant in (d as Dictionary).get("nodes", []):
				var lv := str((n as Dictionary).get("level", "")) if n is Dictionary else ""
				if lv != "" and not keys.has(lv):
					keys.append(lv)
	for k in keys:
		var st: Dictionary = stats.get(k, {"medals": 0, "rescued": 0, "best": 0.0})
		st.medals = 7  # (all three crowns)
		stats[k] = st
	for w in Seeds.COUNTS.size():
		for place: String in Seeds.COUNTS[w]:
			seed_finds[place] = (1 << int(Seeds.COUNTS[w][place])) - 1
	seeds_hatched = seeds_total() / SEEDS_PER_HATCH  # (nothing left to hatch all at once)
	seen_maps["opening"] = true
	var hats: Array = []
	for i in Hats.count():
		hats.append(Hats.id_of(i))
	var pets: Array = range(Followers.VARIANTS)
	for slot in 24:
		var o: Dictionary = owned_of(slot).duplicate(true)
		o.hats = hats.duplicate()
		o.trails = MapMenus.TRAILS.keys()
		o.costumes = Costumes.ids()
		o.pets = pets.duplicate()
		owned[slot] = o
		wallets[slot] = maxi(int(wallets.get(slot, 0)), 99999)
	for id in Stickers.ids():
		if not stickers.has(id):
			stickers.append(id)


## The one-file save from before slots: its settings become the shared settings,
## the rest slot 1 (it's kept, renamed, so nothing is lost).
func _adopt_legacy() -> void:
	if not FileAccess.file_exists(LEGACY_PATH) or FileAccess.file_exists(SETTINGS_PATH):
		return
	var old := ConfigFile.new()
	if old.load(LEGACY_PATH) != OK:
		return
	var sc := ConfigFile.new()
	sc.set_value("settings", "values", old.get_value("settings", "values", {}))
	sc.set_value("saves", "slot", 1)
	sc.save(SETTINGS_PATH)
	if not FileAccess.file_exists(slot_path(1)):
		old.erase_section("settings")
		old.save(slot_path(1))
	DirAccess.rename_absolute(LEGACY_PATH, "user://progress_before_slots.cfg")


## Plays slot `n` from now on (its progress, achievements and coins).
func use_slot(n: int) -> void:
	n = clampi(n, 1, SLOTS)
	Achievements.flush()
	save_slot = n
	save_path = slot_path(n)
	if persist:
		var sc := ConfigFile.new()
		load_cfg(sc, SETTINGS_PATH)
		sc.set_value("saves", "slot", n)
		sc.save(SETTINGS_PATH)
	load_progress()
	Achievements.reload()
	Goals.load_save()
	level_index = continue_level()


## Wipes slot `n` back to a fresh game (and reloads it if it's the one in play).
func clear_slot(n: int) -> void:
	if n == DEV_SLOT:
		return  # (DEV is always everything)
	if persist and FileAccess.file_exists(slot_path(n)):
		DirAccess.remove_absolute(slot_path(n))
	if n == save_slot:
		Achievements.forget()
		Goals.load_save()
		load_progress()
		level_index = continue_level()


## A line about slot `n`: how far it got, or "Empty".
func slot_summary(n: int) -> String:
	if n == DEV_SLOT:
		return "100%: everything unlocked, for playtesting"
	var cfg := ConfigFile.new()
	if load_cfg(cfg, slot_path(n)) != OK:
		return "Empty"
	var st: Dictionary = cfg.get_value("progress", "stats", {})
	var medals := 0
	for k in st:
		var bits := int((st[k] as Dictionary).get("medals", 0)) if st[k] is Dictionary else 0
		while bits > 0:
			medals += bits & 1
			bits >>= 1
	var coins := 0
	var w: Dictionary = cfg.get_value("economy", "wallets", {})
	for k in w:
		coins += int(w[k])
	var got: Dictionary = cfg.get_value("achievements", "done", {})
	var lv := clampi(int(cfg.get_value("progress", "unlocked", 1)), 1, LEVELS.size())
	var many := func(k: int, word: String) -> String: return "%d %s%s" % [k, word, "" if k == 1 else "s"]
	return "%s open, %s, %s, %s" % [many.call(lv, "level"), many.call(medals, "crown"), many.call(coins, "coin"),
		many.call(got.size(), "achievement")]


## Windows' XInput only sees 4 Xbox-style pads at once. SDL's raw-input driver
## sees them all, but it has to be chosen before the engine starts, so an
## exported Windows build restarts itself once with it switched on. (From
## source, play.bat does the same; the editor's Run keeps the 4-pad limit.)
## True in the first process of a Windows start, which hands over to the relaunched one and quits.
var relaunching := false


func _relaunch_for_raw_input() -> bool:
	if OS.get_name() != "Windows" or not OS.has_feature("template") or DisplayServer.get_name() == "headless":
		return false
	if OS.get_environment("SDL_JOYSTICK_RAWINPUT") != "" or OS.get_cmdline_user_args().has("--raw-input"):
		return false
	OS.set_environment("SDL_JOYSTICK_RAWINPUT", "1")
	var args := OS.get_cmdline_args()
	if not args.has("--"):
		args.append("--")
	args.append("--raw-input")  # (guards against a restart loop)
	if OS.create_process(OS.get_executable_path(), args) <= 0:
		return false
	relaunching = true
	get_tree().quit()
	return true


## The game was called "Project Platformer" before STACKERZ, and Godot names the
## user:// folder after the game. On the first run under the new name, copy the
## progress, editor autosaves and user levels / maps over from the old folder.
func _adopt_old_save() -> void:
	var old := OS.get_user_data_dir().get_base_dir().path_join("Project Platformer")
	if FileAccess.file_exists(LEGACY_PATH) or not DirAccess.dir_exists_absolute(old):
		return
	for f in ["progress.cfg", "editor_autosave.json", "world_editor_autosave.json"]:
		if FileAccess.file_exists(old.path_join(f)):
			DirAccess.copy_absolute(old.path_join(f), "user://" + f)
	for dir in ["levels", "levels/minigames", "maps"]:
		var from := old.path_join(dir)
		if not DirAccess.dir_exists_absolute(from):
			continue
		DirAccess.make_dir_recursive_absolute("user://" + dir)
		for f in DirAccess.get_files_at(from):
			if f.ends_with(".json"):
				DirAccess.copy_absolute(from.path_join(f), "user://%s/%s" % [dir, f])


## Push the settings to the audio buses and the window.
func apply_settings() -> void:
	Music.set_bus_volume(&"Master", float(settings.volume))
	Music.set_bus_volume(&"Music", float(settings.music))
	Music.set_bus_volume(&"SFX", float(settings.sfx))
	Music.set_bus_volume(&"Ambience", float(settings.ambience))
	KeyboardBridge.sync_helper()
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.window_get_mode()
		var full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if full != bool(settings.fullscreen):
			# (out of fullscreen on a PC: maximized, as it starts - a plain window is the game's full 1920 x 1080,
			# which on a 1080p screen covers it all with its title bar off the top, so nothing seemed to change)
			var want := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else \
				(DisplayServer.WINDOW_MODE_WINDOWED if OS.has_feature("web") else DisplayServer.WINDOW_MODE_MAXIMIZED)
			DisplayServer.window_set_mode(want)
			var esc_locked: bool = bool(settings.fullscreen) and _web_lock_escape()
			if phone_web():  # (no keyboard: no F11 to talk about)
				_screen_note("Fullscreen on" if settings.fullscreen else "Fullscreen off")
			else:
				_screen_note(("Fullscreen on  -  F11 to leave" if esc_locked or not OS.has_feature("web") else "Fullscreen on  -  F11 or Esc to leave")
					if settings.fullscreen else "Fullscreen off  -  F11 to go back")


## How big the menus and HUD are, and how sharp the 3D world is drawn (Settings: UI size,
## 3D resolution). Auto: a phone in a browser gets a bigger UI (its screen is small) and the 3D
## resolution follows the frame rate (lower when it's slow, back up when there's room); a PC
## keeps 100%. The 2D levels' camera makes up for the UI size (StageCamera), so a level shows
## the same either way.
const PC_UI := 1.2   # (a PC's own size: everything a fifth bigger than drawn; a phone's fits its screen)
const UI_SIZES := {"ui_100": 1.0, "ui_115": 1.15, "ui_130": 1.3, "ui_145": 1.45}
const RES_SCALES := {"res_100": 1.0, "res_85": 0.85, "res_70": 0.7, "res_50": 0.5}
var _ui_scale := 1.0
var _res_scale := 1.0
var _view_t := 0.0
var _perf_t := 0.0
var _fast_secs := 0
var _bad_secs := 0      # Auto 3D resolution: seconds in a row too slow (one slow second is a hitch, not a trend)
var _calm_until := 0    # ...and nothing is measured until then (a scene loading, the tab coming back)
var _scene_id := 0
var _res_changed_ms := 0  # when Auto last changed the 3D resolution (each change rebuilds the 3D buffers: a hitch)
var _raised_ms := -100000 # ...and when it last went up
var _res_cap := 1.0       # Auto won't go back above this in this scene: it went up and straight back down before
var _win_size := Vector2i.ZERO
static var _phone := -1
var _slow_secs := 0     # a phone: seconds still slow at the lowest 3D resolution (then a steady 30)
var _capped_secs := 0   # ...and how long it's been held at 30 (it tries 60 again now and then)
const PHONE_CAP_FPS := 30
const PHONE_RETRY_SECS := 300  # (each try is a stutter: not too often)
const RES_COOLDOWN_MS := 8000   # Auto changes the resolution at most this often
const RES_UP_SECS := 10         # ...and only goes up after this many smooth seconds in a row


func ui_scale() -> float:
	return _ui_scale


## The browser build on a phone / tablet: its phone versions of things (the menu blur, the UI
## size, the 3D resolution, the notch margins...). A touchscreen alone isn't enough: plenty of
## desktops and laptops have one (or a pen) and report it, and they'd get a phone's blurrier, capped
## game. A phone's main pointer is a finger (coarse), or its browser says it's a phone.
## What's set after the browser lost its graphics (out of video memory: the page's "context lost" handler, in the
## export's head include, marks it and restarts): no sun shadows, the 3D drawn a little smaller.
const LITE_SETTINGS := {"shadows": false, "render_scale": "res_85"}


## The page restarted itself after the graphics ran out (localStorage stackerz_lite, set by the head include).
static func lite_web() -> bool:
	if _lite < 0:
		_lite = 0
		if OS.has_feature("web") and DisplayServer.get_name() != "headless":
			var v: Variant = JavaScriptBridge.eval("(function(){ try { return localStorage.getItem('stackerz_lite') === '1' ? 1 : 0; } catch (e) { return 0; } })()", true)
			_lite = 1 if v != null and int(v) == 1 else 0
	return _lite == 1


static var _lite := -1


static func phone_web() -> bool:
	if _phone < 0:
		_phone = 0
		if OS.has_feature("web") and DisplayServer.get_name() != "headless" and DisplayServer.is_touchscreen_available():
			var v: Variant = JavaScriptBridge.eval("((window.matchMedia && matchMedia('(pointer: coarse)').matches) || "
				+ "/Android|iPhone|iPad|iPod|Mobile/i.test(navigator.userAgent)) ? 1 : 0", true)
			_phone = 1 if v != null and int(v) == 1 else 0
	return _phone == 1


var _upright_told := false
var _portrait_js := -1
## A phone held upright with Allow portrait off (Graphics): the game is covered by a "turn sideways" sign
## (the touch controls hide under it) - landscape either way round plays. On: upright plays too (experimental).
var upright_covered := false


func _portrait_tick(upright: bool) -> void:
	var allow := bool(settings.get("allow_portrait", false))
	if OS.has_feature("web") and int(allow) != _portrait_js:  # (the page's fullscreen lock follows the setting)
		_portrait_js = int(allow)
		JavaScriptBridge.eval("window.__allowPortrait=%s;try{if(screen.orientation){if(%s){screen.orientation.unlock&&screen.orientation.unlock();}else if(document.fullscreenElement||matchMedia('(display-mode: standalone)').matches){screen.orientation.lock('landscape').catch(function(){});}}}catch(e){}" % ["true" if allow else "false", "true" if allow else "false"])
	var cover := upright and not allow
	if cover != upright_covered:
		upright_covered = cover
		_show_upright_cover(cover)
	_upright_told = upright


func _show_upright_cover(on: bool) -> void:
	var old := get_node_or_null("UprightCover")
	if old != null:
		old.queue_free()
	if not on or DisplayServer.get_name() == "headless":
		return
	var layer := CanvasLayer.new()
	layer.name = "UprightCover"
	layer.layer = 125
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.11, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	dim.add_child(box)
	var icon := Control.new()  # (a phone turning on its side: its outline and a curved arrow round it)
	icon.custom_minimum_size = Vector2(220, 220)
	icon.draw.connect(func() -> void:
		var c := icon.size * 0.5
		var ink := Color(0.62, 0.86, 1.0)
		var body := Transform2D(deg_to_rad(-20.0), c)
		var pts := PackedVector2Array()
		for v: Vector2 in [Vector2(-38, -66), Vector2(38, -66), Vector2(38, 66), Vector2(-38, 66), Vector2(-38, -66)]:
			pts.append(body * v)
		icon.draw_polyline(pts, ink, 8.0, true)
		icon.draw_circle(body * Vector2(0, 50), 6.0, ink)
		icon.draw_arc(c, 100.0, deg_to_rad(-150.0), deg_to_rad(-40.0), 24, ink, 8.0, true)
		var tip := c + Vector2.from_angle(deg_to_rad(-40.0)) * 100.0
		icon.draw_colored_polygon(PackedVector2Array([tip + Vector2(-4, -22), tip + Vector2(20, 8), tip + Vector2(-22, 10)]), ink))
	box.add_child(icon)
	for t: Array in [["Turn your phone sideways", 64, Color(1, 1, 1)], ["(either way round)", 42, Color(0.62, 0.86, 1.0)],
			["Or turn on Graphics > Allow portrait (experimental)", 32, Color(0.7, 0.75, 0.85)]]:
		var l := Hud.pixel_label(int(t[1]), t[2])
		l.text = str(t[0])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = minf(900.0, get_viewport().get_visible_rect().size.x * 0.85)
		box.add_child(l)


## On a PC the game keeps to the screen's own rate itself. Mostly vsync does that already, but a graphics driver can be
## set to let frames past it (Radeon's Enhanced Sync, with a frame limit of 65 on a 60 Hz screen): then five frames a second
## are drawn and never seen, which looks choppy, and the driver holds its limit by keeping a processor core busy.
static func pace_for(hz: float) -> int:
	if hz <= 1.0:
		return 0  # (not known: nothing held back)
	for std: int in [24, 30, 48, 50, 60, 72, 75, 90, 100, 120, 144, 165, 170, 180, 200, 240, 280, 300, 360, 480, 500]:
		if absf(hz - std) <= 1.01:  # (59.94, or cut short to 59: a 60 Hz screen)
			return std
	return ceili(hz)


func _pace_tick() -> void:
	if OS.has_feature("web") or OS.has_feature("movie") or DisplayServer.get_name() == "headless":
		return
	var want := pace_for(DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()))
	if Engine.max_fps != want:
		Engine.max_fps = want


func _display_tick(dt: float) -> void:
	_view_t -= dt
	if _view_t <= 0.0:
		_view_t = 0.5
		_pace_tick()  # (the window may have moved to another screen)
		# (asking the page for its size makes the browser lay it out again: only when the window changed)
		var win := DisplayServer.window_get_size()
		var upright := phone_web() and win.y > win.x * 1.1
		_portrait_tick(upright)
		var typing := get_viewport().gui_get_focus_owner() is LineEdit and phone_web()
		if typing:
			pass  # (a phone's keyboard is up and may squash the page: the UI keeps its size till it's down)
		elif win != _win_size or not str(settings.get("ui_size", "ui_auto")) == "ui_auto":
			if win != _win_size:
				_safe_t = -1.0  # (turned sideways: the notch moved)
			_win_size = win
			var want := _wanted_ui_scale()
			if absf(want - _ui_scale) > 0.01:
				_ui_scale = want
				get_tree().root.content_scale_factor = want
	var mode := str(settings.get("render_scale", "res_auto"))
	if RES_SCALES.has(mode):
		_set_res(RES_SCALES[mode])
		if phone_web():  # (the sharp picture kept, whatever: a phone too slow for it gets the steady 30, below)
			_steady_phone(dt)
		return
	if not phone_web():
		# (a PC, and a computer's browser too: always sharp. Lowering it there looked much worse
		# and didn't make a computer's browser any smoother; the steps down are for phones)
		_set_res(1.0)
		return
	# A new scene (a level, the map) loads and compiles its shaders: that second's slow, but it
	# says nothing about how the game runs. Only steady slowness lowers the resolution.
	var scene := get_tree().current_scene
	var sid := scene.get_instance_id() if scene != null else 0
	if sid != _scene_id:
		_scene_id = sid
		_calm_until = Time.get_ticks_msec() + 3000
		_res_cap = 1.0
	_perf_t += dt
	if _perf_t < 1.0:
		return
	_perf_t = 0.0
	if Time.get_ticks_msec() < _calm_until:
		_bad_secs = 0
		return
	var fps := Engine.get_frames_per_second()
	if _phone_cap(fps):
		return
	# A phone. Every change rebuilds the 3D buffers (a hitch of its own), so: rarely, and never
	# see-sawing. Down after two slow seconds in a row, at most every RES_COOLDOWN_MS; up only after
	# RES_UP_SECS smooth ones; and if going up made it slow again straight away, it stays at the
	# lower one for the rest of the scene.
	var now := Time.get_ticks_msec()
	var settled := now - _res_changed_ms >= RES_COOLDOWN_MS
	if fps < 52.0:
		_fast_secs = 0
		_bad_secs += 1
		if _bad_secs >= 2 and settled and _res_scale > 0.5:
			_bad_secs = 0
			if now - _raised_ms < 20000:
				_res_cap = _res_scale - 0.1  # (it was fine one step down: that's this scene's ceiling)
			_set_res(maxf(_res_scale - (0.1 if fps < 40.0 else 0.05), 0.5))
			_res_changed_ms = now
	elif fps >= 57.0:
		_bad_secs = 0
		_fast_secs += 1
		if _fast_secs >= RES_UP_SECS and settled and _res_scale + 0.05 <= _res_cap + 0.001:
			_fast_secs = 0
			_set_res(_res_scale + 0.05)
			_res_changed_ms = now
			_raised_ms = now
	else:
		_bad_secs = 0
		_fast_secs = 0


## A phone in a browser that's still slow at the lowest 3D resolution gets a steady 30 frames a
## second instead of a choppy 40-something. (Android slows its processor down while nobody touches
## the screen, and a Bluetooth controller doesn't count as touching it; with the frame rate held
## even there's room to spare, so the game stops skipping and the sound - mixed between frames in a
## browser - stops crackling.) Every couple of minutes it tries full speed again. True while held at 30.
func _phone_cap(fps: float) -> bool:
	if not phone_web():
		return false
	if Engine.max_fps == PHONE_CAP_FPS:
		_capped_secs += 1
		if _capped_secs < PHONE_RETRY_SECS:
			return true
		Engine.max_fps = 0  # (try full speed: the phone may be cooler, plugged in, or being touched)
		_capped_secs = 0
		_slow_secs = 0
		return false
	if fps < 50.0 and (_res_scale <= 0.55 or RES_SCALES.has(str(settings.get("render_scale", "res_auto")))):
		_slow_secs += 1
		if _slow_secs >= 3:
			Engine.max_fps = PHONE_CAP_FPS
			_slow_secs = 0
			_capped_secs = 0
			return true
	else:
		_slow_secs = 0
	return false


## Once a second, a scene's first few aside (it's still loading and building its shaders): too slow for 60?
func _steady_phone(dt: float) -> void:
	var scene := get_tree().current_scene
	var sid := scene.get_instance_id() if scene != null else 0
	if sid != _scene_id or Loading.busy() or ArrivalMovie.on() or (scene != null and scene.has_node(^"ShaderTail")):
		_scene_id = sid
		_calm_until = Time.get_ticks_msec() + 3000
	_perf_t += dt
	if _perf_t < 1.0:
		return
	_perf_t = 0.0
	if Time.get_ticks_msec() >= _calm_until:
		_phone_cap(Engine.get_frames_per_second())


func _set_res(v: float) -> void:
	v = clampf(v, 0.5, 1.0)
	var root := get_tree().root
	if is_equal_approx(v, root.scaling_3d_scale):
		_res_scale = v
		return
	_res_scale = v
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = v


func _wanted_ui_scale() -> float:
	var mode := str(settings.get("ui_size", "ui_auto"))
	if UI_SIZES.has(mode):
		return UI_SIZES[mode]
	if not phone_web():
		return PC_UI
	var css = JavaScriptBridge.eval("Math.min(window.innerWidth, window.innerHeight)", true)
	var short := float(css) if css != null else 0.0
	if short <= 0.0 or short >= 700.0:
		return 1.0  # (a tablet or a big screen: as it is)
	return clampf(585.0 / short, 1.0, 1.5)


## A phone's notch, rounded corners and home bar, in viewport pixels (left, top, right, bottom): the
## HUD keeps inside them while the game's picture fills the whole screen. Zero off the web build.
var _safe := Vector4.ZERO
var _safe_t := -1.0


func safe_insets() -> Vector4:
	if not OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return Vector4.ZERO
	var now := Time.get_ticks_msec() / 1000.0
	if now - _safe_t > 3.0 or _safe_t < 0.0:  # (it makes the browser lay the page out: the notch doesn't move)
		_safe_t = now
		var css = JavaScriptBridge.eval("window.__safeInsets ? window.__safeInsets() : ''", true)
		var parts := str(css).split(",")
		if parts.size() == 5 and float(parts[4]) > 0.0:
			var k := get_viewport().get_visible_rect().size.x / float(parts[4])  # (CSS pixels -> viewport)
			_safe = Vector4(float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3])) * k
	return _safe


## In a browser, Esc would throw the game out of fullscreen (and it's the pause button): the
## Keyboard Lock asks the browser to hand a quick Esc to the game instead (holding Esc still
## leaves). Chrome / Edge only; true when it's asked for.
func _web_lock_escape() -> bool:
	if not OS.has_feature("web"):
		return false
	var ok = JavaScriptBridge.eval("(function(){try{if(window.top===window&&navigator.keyboard&&navigator.keyboard.lock){navigator.keyboard.lock(['Escape']).catch(function(){});return true;}}catch(e){}return false;})()", true)
	return bool(ok)  # (a 0 or 1 from the browser: `== true` is an error, and lost the note about fullscreen)


## Graphics' Quality: every part's style (Styles) and the art style at once. High is 3D, Medium ink, Low
## pixel; set one part on its own and it reads Custom.
const QUALITY := {"high": ["3d", "3d"], "medium": ["ink", "ink"], "low": ["pixel", "pixel"]}


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	if key == "quality" and str(value) in QUALITY:  # (Graphics: every part's style at once)
		for part in Styles.PARTS:
			settings[Styles.key(part)] = QUALITY[str(value)][0]
		settings["art_style"] = QUALITY[str(value)][1]
		settings["lighting"] = str(value) != "low"  # (Low: no lighting effects, ambient bits or 3D shadows either)
		settings["shadows"] = str(value) != "low"
		Art.forget_frames()
		apply_settings()
		save_settings()
		for part in Styles.PARTS:
			setting_changed.emit(Styles.key(part))
		setting_changed.emit("art_style")
		setting_changed.emit(key)
		return
	if key.ends_with("_style") and QUALITY.has(str(settings.get("quality", ""))):
		var q: Array = QUALITY[str(settings.quality)]
		if str(value) != (str(q[1]) if key == "art_style" else str(q[0])):
			settings["quality"] = "custom"  # (one part set on its own: a mix)
	if key.ends_with("_style") and key != "art_style":
		Art.forget_frames()
	if key == "models":
		rig_fallback = false  # (a fresh choice: Auto measures again)
	if key == "art_style":
		Art.forget_frames()  # sprites built from now on use the other sheets (and the scene swaps its own: setting_changed)
	apply_settings()
	save_settings()
	setting_changed.emit(key)


func save_settings() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	load_cfg(cfg, SETTINGS_PATH)
	cfg.set_value("settings", "values", settings)
	cfg.save(SETTINGS_PATH)


## A short note in the middle top of the screen, over everything (fullscreen on or off, the mouse
## locked): it fades by itself. low: a third of the way down instead, clear of the web page's own tip
## at the top.
func _screen_note(text: String, low := false) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var layer := get_node_or_null("ScreenNote") as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "ScreenNote"
		layer.layer = 120
		add_child(layer)
	for c in layer.get_children():
		c.queue_free()
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.06, 0.13, 0.92)
	st.border_color = Color(0.62, 0.86, 1.0)
	st.set_border_width_all(3)
	st.set_corner_radius_all(12)
	st.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", st)
	var l := Hud.pixel_label(36, Color(0.62, 0.86, 1.0))
	l.text = text
	panel.add_child(l)
	layer.add_child(panel)
	panel.reset_size()
	var view := get_viewport().get_visible_rect().size
	panel.position = Vector2((view.x - panel.size.x) * 0.5, view.y * 0.32 if low else 40.0)
	var tw := panel.create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(panel, "modulate:a", 0.0, 0.5)
	tw.tween_callback(panel.queue_free)


## The browser build: a note whenever a controller comes or goes (phones' Bluetooth pads included:
## the browser only shows a pad once one of its buttons is pressed), and on a phone or tablet with
## none yet, how to play.
func _web_start() -> void:
	# (the tab coming back to the front: its first second back is slow, and isn't a trend)
	_js_shown = JavaScriptBridge.create_callback(func(_a: Array) -> void: _calm_until = Time.get_ticks_msec() + 2000)
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _js_shown)
	if phone_web():
		_set_res(0.8)  # (a phone: start a bit lower, Auto climbs back up when it's smooth)
		# Keep the screen on: on a phone, controller presses don't count as using it, so it would
		# dim and lock mid-level. (Asked again whenever the page comes back: the browser drops it.)
		JavaScriptBridge.eval("(function(){if(!('wakeLock' in navigator))return;var ask=function(){" +
			"if(document.visibilityState==='visible')navigator.wakeLock.request('screen').catch(function(){});};" +
			"ask();document.addEventListener('visibilitychange',ask);document.addEventListener('pointerdown',ask);})()", true)
	add_child(CloudSave.new())  # (the saves backed up to quoats.xyz under this browser's save code)
	Input.joy_connection_changed.connect(func(device: int, connected: bool) -> void:
		var pad_name := InputHub.pad_name(device) if connected else "Controller"
		_screen_note(("%s connected" % pad_name) if connected else ("%s disconnected" % pad_name)))
	if phone_web() and Input.get_connected_joypads().is_empty():
		await get_tree().create_timer(1.5).timeout
		_screen_note("Connect a Bluetooth controller, then press any button on it", true)
	# iPhone / iPad in Safari (not yet opened from the home screen): how to make it an app
	var ios_tab: Variant = JavaScriptBridge.eval("/iPad|iPhone|iPod/.test(navigator.userAgent) && !navigator.standalone && !(window.matchMedia && matchMedia('(display-mode: standalone)').matches) && window.self === window.top", true)
	if ios_tab:  # (the browser gives a 0 or 1, never a true)
		await get_tree().create_timer(5.0).timeout
		_screen_note("Play it like an app: Share, then Add to Home Screen", true)


## In a browser (the web build): the mouse is locked to the game while you play (a level or the map),
## so a stray click can't leave the page; the browser lets it go on Esc, and a click takes it back.
## Leaving fullscreen with the browser's own Esc is noticed too.
var _web_locked := false
var _js_shown: JavaScriptObject
var _last_mode := -1


func _process(_dt: float) -> void:
	Net.phase_tick(_dt / maxf(Engine.time_scale, 0.01))
	if DisplayServer.get_name() == "headless":
		return
	_display_tick(_dt)
	if not OS.has_feature("web"):
		return
	var mode := DisplayServer.window_get_mode()
	if _last_mode == DisplayServer.WINDOW_MODE_FULLSCREEN and mode != DisplayServer.WINDOW_MODE_FULLSCREEN and bool(settings.fullscreen):
		settings.fullscreen = false  # (the browser's Esc took it out)
		save_settings()
		_screen_note("Fullscreen off" if phone_web() else "Fullscreen off  -  F11 to go back")
	_last_mode = mode
	if _web_locked and not _web_lock_wanted() and not mouse_look and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_web_locked = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # (back in the menus: the pointer's needed)
	elif not _web_lock_wanted():
		_web_locked = false


func _web_lock_wanted() -> bool:
	var scene := get_tree().current_scene
	return OS.has_feature("web") and scene != null and (scene is World or scene.get_script() == load("res://scripts/map/world_map.gd")) \
		and not get_tree().paused and not phone_web() 		and BotsPanel.open_count == 0 and not _menu_up(scene)  # (a phone has no mouse to lock: a tap only brought up Chrome's cursor banner; a menu needs the pointer)


## A menu is up in a level or on the map (pause, the mini menus, the shop / inventory, a panel):
## the mouse stays free for it, or every click on an option locked it again.
static func _menu_up(scene: Node) -> bool:
	var h: Variant = scene.get("hud")
	if h is Hud and (h as Hud)._panel != null and (h as Hud)._panel.visible:
		return true
	var mini: Variant = scene.get("_mini")
	if mini is MiniPause and not (mini as MiniPause).menus.is_empty():
		return true
	if scene.get("_menu") != null or scene.get("_paused") == true or scene.get("_bots_page") != null 			or scene.get("_inv_menu") != null or scene.get("_rebind") != null:
		return true
	return scene is World and (scene as World).state == World.State.PAUSED


## F11 toggles fullscreen anywhere. LineEdits in Godot can capture/confine the
## mouse while selecting; only mouse_look wants a captured cursor, and a click
## outside a text field (or Escape) should hand the keyboard back.
func _input(event: InputEvent) -> void:
	InputHub.note_event(event)  # (a keyboard that's a gamepad too: InputHub.is_echo)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		set_setting("fullscreen", not settings.fullscreen)
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_META:
		free_mouse()  # (the Windows key: off to the Start menu, so the mouse is let go)
	if mouse_freed and event is InputEventMouseButton and event.pressed:
		mouse_freed = false  # (a click back in the game: the camera may have the mouse again)
	if _web_lock_wanted():
		# (a browser only locks the mouse on a click or key: ask on each one until it's locked)
		# (the first time any press; once Esc has freed it, only a click, so playing on the keys doesn't snatch it back)
		var asks := event is InputEventMouseButton or (event is InputEventKey and not _web_locked)
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and asks and event.is_pressed():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			if not _web_locked:
				_screen_note("Mouse locked to the game  -  Esc frees it")
			_web_locked = true
		return
	_unstick_text_cursor(event)


## The keyboard player steering the camera with the mouse heads out of the game (the Windows key, the window losing
## focus): the mouse is let go - nothing pauses or opens, so a screenshot shows the game as it is - till a click back in.
## Only the mouse: the camera's turn goes out with the inputs, so nothing the game runs on changes.
var mouse_freed := false


func free_mouse() -> void:
	if not mouse_look:
		return  # (the mouse isn't held: nothing to let go of)
	mouse_freed = true
	mouse_look = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not OS.has_feature("web"):
		free_mouse()  # (Alt+Tab, a click on another window)
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and (economy_due or seeds_due):
		save_seeds()
		save_economy()  # (a phone's tab may not come back)


func _unstick_text_cursor(event: InputEvent) -> void:
	if DisplayServer.get_name() == "headless" or mouse_look:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var vp := get_viewport()
	if vp == null:
		return
	var f := vp.gui_get_focus_owner()
	if f == null or not (f is LineEdit or f is TextEdit):
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and not (f as Control).get_global_rect().has_point(mb.global_position):
			f.release_focus()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		f.release_focus()
		vp.set_input_as_handled()


# --- Each player's own: wallet, stored power-ups, cosmetics (by slot, saved) ---

const STORAGE_MAX := 8
## slot -> coins. Everything a player collects goes in their own wallet.
var wallets: Dictionary = {}
## slot -> [power-up kinds] kept for later (the map's storage menu, Spin, picks one for the next level).
var storage: Dictionary = {}
## slot -> {"hats": [hat ids bought], "trails": [trail ids bought], "trail": the one worn ("" none),
##   "pets": [sprout kinds freed], "pets_on": [the ones following you],
##   "costumes": [costume ids owned], "costume": the one worn ("" none),
##   "pet_xp": {sprout kind: its XP}, "buddy": the one picked, "treats": how many (PetGrowth)}
var owned: Dictionary = {}


func coins_of(slot: int) -> int:
	return int(wallets.get(slot, 0))


func add_coins(slot: int, n: int) -> void:
	if slot < 0 or n == 0:
		return
	wallets[slot] = maxi(coins_of(slot) + n, 0)
	SoulLight.coins(slot, n)  # (each coin a little brighter round them: presentation only)


## Pay `n` from `slot`'s wallet. False (and nothing paid) when they can't afford it.
func spend(slot: int, n: int) -> bool:
	if coins_of(slot) < n:
		return false
	wallets[slot] = coins_of(slot) - n
	save_economy()
	return true


func stored(slot: int) -> Array:
	return storage.get(slot, [])


## Put a power-up in `slot`'s storage. False when it's full.
func store_power(slot: int, kind: String) -> bool:
	var s: Array = stored(slot).duplicate()
	if s.size() >= STORAGE_MAX:
		return false
	s.append(kind)
	storage[slot] = s
	return true


## Use one stored power-up for `recipient`'s next level, removing it from `owner`.
func give_stored(owner: int, i: int, recipient: int) -> String:
	var s: Array = stored(owner).duplicate()
	if i < 0 or i >= s.size() or not roster.any(func(e: Dictionary) -> bool: return int(e.slot) == recipient):
		return ""
	var kind := str(s[i])
	s.remove_at(i)
	storage[owner] = s
	queue_power(recipient, kind)
	return kind


## The power-up wheel's pick (WheelInput): stored power-up `i` joins `held` (`slot`'s power-ups in play) as its
## newest. Power-ups stack as they do in play (Player.give): only one that can't be held with it goes into
## storage in its place - the spin weapon they hold when it's a weapon (one at a time), else, when they already
## hold the most there's room for (Tuning.MAX_POWERS), the oldest. Otherwise it just leaves storage. Returns
## [the one taken out of storage, the one put in ("" none)], or [] when nothing changes (no such slot, or held already).
## Every machine makes it from the same input on the same tick (online the guests play the host's storage).
func swap_stored(slot: int, i: int, held: Array) -> Array:
	var s: Array = stored(slot).duplicate()
	if i < 0 or i >= s.size():
		return []
	var kind := str(s[i])
	if kind == "" or held.has(kind):
		return []
	var out := ""
	if kind in Player.WEAPONS:
		for k in held:
			if str(k) in Player.WEAPONS:
				out = str(k)
	if out == "" and kind not in ["star", "twin"] and held.size() >= Tuning.MAX_POWERS:
		out = str(held.front())
	if out == "":
		s.remove_at(i)
	else:
		s[i] = out
	storage[slot] = s
	return [kind, out]


## Power-ups `slot` starts the next level with (next_powers; they stack like in play).
func queue_power(slot: int, kind: String) -> void:
	var q: Array = queued(slot).duplicate()
	q.append(kind)
	next_powers[slot] = q


func queued(slot: int) -> Array:
	var q: Variant = next_powers.get(slot, [])
	return [q] if q is String else (q as Array)


func map_powers_for(slot: int) -> Array:
	var out: Array = map_powers.get(slot, []).duplicate()
	out.append_array(queued(slot))
	return out


func owned_of(slot: int) -> Dictionary:
	return owned.get(slot, {"hats": [], "trails": [], "trail": ""})


func owns_hat(slot: int, hat: String) -> bool:
	return (owned_of(slot).hats as Array).has(hat)


## The crown hats this save has earned: crown_gold / crown_silver / crown_bronze once a level's
## crown of that colour (1, 2, 3) has been found anywhere. (Each world's own crown is hidden on its
## 3D map: a secret_hat there, kept like any found hat.)
const CROWN_TIERS := ["gold", "silver", "bronze"]


func crown_hats() -> Array[int]:
	var out: Array[int] = []
	for t in 3:
		var i := Hats.index_of("crown_" + CROWN_TIERS[t])
		if i < 0:
			continue
		for k in stats:
			if has_medal(str(k), t + 1):
				out.append(i)
				break
	return out


## The hats `slot` can wear: everything achievements unlocked, plus what they bought.
func hats_for(slot: int, shared := false) -> Array[int]:
	var out: Array[int] = Achievements.unlocked_hats(shared)
	for i in crown_hats():  # the crowns found: each world's gold, silver and bronze, to wear
		if not out.has(i):
			out.append(i)
	for h in owned_of(slot).hats:
		var i := Hats.index_of(str(h))
		if i >= 0 and not out.has(i):
			out.append(i)
	out.sort()
	return out


func trail_of(slot: int) -> String:
	return str(owned_of(slot).get("trail", ""))


## The costume `slot` wears (Costumes id, "" none), and the ones they own.
func costume_of(slot: int) -> String:
	return str(owned_of(slot).get("costume", ""))


func owns_costume(slot: int, id: String) -> bool:
	return (owned_of(slot).get("costumes", []) as Array).has(id) or Achievements.earned("costume", id)


func owns_trail(slot: int, id: String) -> bool:
	return (owned_of(slot).get("trails", []) as Array).has(id) or Achievements.earned("trail", id)


## Every costume / trail `slot` can wear: bought, found or earned.
func costumes_of(slot: int) -> Array:
	return Costumes.ids().filter(func(c: String) -> bool: return owns_costume(slot, c))


func trails_of(slot: int) -> Array:
	return MapMenus.TRAILS.keys().filter(func(t: String) -> bool: return owns_trail(slot, t))


## The sprout kinds `slot` has freed (Followers.NAMES).
func pets_of(slot: int) -> Array:
	var pets: Array = owned_of(slot).get("pets", [])
	for v in Followers.STARTERS:  # (everyone's from the start, on every save, old or new)
		if not pets.has(v):
			pets = pets + [v]
	return pets


## A sprout freed by `slot`: into their collection. True if it's a new kind.
func add_pet(slot: int, v: int) -> bool:
	if pets_of(slot).has(v):
		return false
	var o: Dictionary = owned_of(slot).duplicate(true)
	var pets: Array = o.get("pets", [])
	pets.append(v)
	o.pets = pets
	set_owned(slot, o)
	return true


## Player `slot` goes into the house `key` ("map#id"): once each per cleared level. False: they've been already.
func use_house(key: String, slot: int) -> bool:
	var k := "%s@%d" % [key, slot]
	var cleared := progress().size()
	if int(house_used.get(k, -1)) == cleared:
		return false
	house_used[k] = cleared
	return true


## Something there's only one of in the world (a hat in a gift, a caged pet out on an island, a boss's or a secret
## pet), found by anyone: into the collection of everyone playing (`kind` "hats" or "pets"; not the bots). True if
## it's new to any of them. Online, every machine does this on the same tick, and a guest keeps its own players' in
## its own save too (keep_own). `slots`: who's playing (empty: the roster).
func find_for_all(kind: String, id: Variant, slots: Array = []) -> bool:
	if slots.is_empty():
		for e in roster:
			if not BotBrain.is_bot(int(e.get("device", 0))):
				slots.append(int(e.slot))
	var fresh := false
	for slot: int in slots:
		if kind == "pets":
			fresh = add_pet(slot, int(id)) or fresh
		elif not owns_hat(slot, str(id)) and not hats_for(slot).has(Hats.index_of(str(id))):
			var o: Dictionary = owned_of(slot).duplicate(true)
			(o.hats as Array).append(str(id))
			set_owned(slot, o)
			fresh = true
	keep_own(kind, id)
	return fresh


## An online guest's own save: it plays with the host's collection, so what's found is kept in its own as well, for
## its first player, its second... (its own slots, as when it plays alone).
func keep_own(kind: String, id: Variant) -> void:
	if not _own_economy is Dictionary:
		return
	var mine: Dictionary = _own_economy.owned
	var n := 0
	for e in (roster if Net.in_round else Net.lobby):
		if int(e.get("peer", 1)) != Net.my_peer() or BotBrain.is_bot(int(e.get("device", 0))):
			continue
		var o: Dictionary = mine.get(n, {"hats": [], "trails": [], "trail": ""})
		var l: Array = o.get(kind, [])
		if not l.has(id):
			l.append(id)
		o[kind] = l
		mine[n] = o
		n += 1
	_save_own("economy", "owned", mine)


## One part of a guest's own save written while it plays the host's game.
func _save_own(section: String, key: String, value: Variant) -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	if open_save(cfg):
		cfg.set_value(section, key, value)
		write_save(cfg)


## The sprouts following `slot` (what Session.parade starts each run with).
func set_pets_on(slot: int, vs: Array) -> void:
	if owned_of(slot).get("pets_on", []) == vs:
		return
	var o: Dictionary = owned_of(slot).duplicate(true)
	o.pets_on = Followers.once(vs)
	set_owned(slot, o)


func set_owned(slot: int, o: Dictionary) -> void:
	owned[slot] = o
	save_economy()


var _own_economy = null  # an online guest's own wallets etc., kept aside while it plays the host's


func use_host_economy(w: Dictionary, s: Dictionary, o: Dictionary) -> void:
	if _own_economy == null:
		_own_economy = {"wallets": wallets, "storage": storage, "owned": owned}
	wallets = w
	storage = s
	owned = o


func restore_own_economy() -> void:
	PetGrowth.flush()  # (what a guest's own pets learned, into its own save)
	if _own_economy is Dictionary:
		wallets = _own_economy.wallets
		storage = _own_economy.storage
		owned = _own_economy.owned
	_own_economy = null


func save_economy() -> void:
	economy_due = false
	if not persist or host_stats != null or _own_economy != null:
		return  # (tests; online guests play the host's game)
	var cfg := ConfigFile.new()
	var save_ok := open_save(cfg)  # (a file that won't read is never written over with just this part)
	cfg.set_value("economy", "wallets", wallets)
	cfg.set_value("economy", "storage", storage)
	cfg.set_value("economy", "owned", owned)
	if save_ok:
		write_save(cfg)


## The same within a couple of seconds (PetGrowth.tick_save; before a switch of save and on leaving, at once): for
## coins picked up one after another - the whole save read and written again for each held a phone up.
var economy_due := false


func save_economy_soon() -> void:
	economy_due = true


## A fresh run from the lobby: everyone starts with full lives.
func new_game(players: Array = []) -> void:
	lives.clear()
	coin_meter = 0
	retry.clear()
	parade.clear()
	for e in (players if not players.is_empty() else roster):  # the pets each player picked come along (the new roster: Session.roster is still the last round's)
		var on: Array = owned_of(int(e.slot)).get("pets_on", [])
		if not on.is_empty():
			parade[int(e.slot)] = Followers.once(on)


func lives_of(slot: int) -> int:
	return int(lives.get(slot, Tuning.START_LIVES))


## Are lives and bubbles on? Online, the host's setting decides for everyone.
func lives_enabled() -> bool:
	return bool(rule("lives"))


func teams_on() -> bool:
	return bool(rule("teams"))


func team_name(team: int) -> String:
	return str(TEAMS[team][0])


func team_color(team: int) -> Color:
	return TEAMS[team][1]


## What a team's colour is edged with where it's drawn thin (a name's bar, a ring): pale round a dark one (Black).
static func team_edge(c: Color) -> Color:
	return Color.WHITE if c.get_luminance() < 0.2 else Color.BLACK


func team_of(slot: int) -> int:
	for e in roster:
		if int(e.slot) == slot:
			return int(e.get("team", 0))
	return 0


## May these two be in one stack? The Team Stack rule (with Teams on): only with your own team (those on none, together).
func may_stack(a: int, b: int) -> bool:
	return not bool(rule("team_stack")) or not teams_on() or team_of(a) == team_of(b)


## The teams of everyone in `slots` (Teams on), each once, those on none left out.
func teams_in(slots: Array) -> Array[int]:
	var out: Array[int] = []
	if teams_on():
		for s: int in slots:
			var t := team_of(s)
			if t != 0 and not out.has(t):
				out.append(t)
	return out


## The next team along, for a player on the pause menu.
func cycle_team(slot: int, dir: int) -> void:
	for e in roster:
		if int(e.slot) == slot:
			e.team = wrapi(int(e.get("team", 0)) + dir, 0, TEAMS.size())


## A game rule (RULES): this machine's setting, or online the host's.
func rule(key: String) -> Variant:
	if host_rules is Dictionary and (host_rules as Dictionary).has(key):
		return host_rules[key]
	if round_rules is Dictionary and (round_rules as Dictionary).has(key):
		return round_rules[key]  # (the host mid-round: every machine plays by the same rules till the next)
	return settings.get(key, DEFAULT_SETTINGS.get(key))


## Online, mid-round: a game rule changed from someone's small menu. The menus run on everyone's input,
## so every machine makes this change on the same tick, and it counts at once, as in couch play
## (the host keeps it, for the next round and its save).
func set_round_rule(key: String, value: Variant) -> void:
	if host_rules is Dictionary:
		host_rules[key] = value
	if round_rules is Dictionary:
		round_rules[key] = value
	if Net.mode != Net.Mode.JOINED:
		set_setting(key, value)


## Every game rule as it stands (what a host sends with each round).
func rules() -> Dictionary:
	var out := {}
	for k in RULES:
		out[k] = rule(k)
	return out


## Progress that decides what's unlocked: the host's while joined online.
func progress() -> Dictionary:
	return host_stats if host_stats is Dictionary else stats


## The world map that holds level i.
func map_for_level(i: int) -> String:
	if map_override != "":
		return map_override
	if levels_override.is_empty() and i >= LEVELS.size() and i < race_count():
		var w := world_of_level(i)
		return str(WORLDS[w].get("map", "res://maps/world_%d.json" % (w + 1)))
	var n := i
	for w in WORLDS.size():
		var count: int = WORLDS[w].levels.size()
		if n < count:
			return str(WORLDS[w].get("map", "res://maps/world_%d.json" % (w + 1)))
		n -= count
	return "res://maps/world_1.json"


func level_count() -> int:
	return levels_override.size() if not levels_override.is_empty() else LEVELS.size()


## Online: the level a round past the campaign's numbers plays, as the host named it (Net: info "level_path"),
## so a guest plays the host's level whatever its own island list says.
var round_level := ""


func level_path(i := -1) -> String:
	if i < 0:
		i = level_index
	if levels_override.is_empty() and i >= LEVELS.size():  # (an island's level past the campaign's)
		if round_level != "" and i == level_index:
			return round_level
		if i < race_count():
			return island_levels()[i - LEVELS.size()]
	var list := levels_override if not levels_override.is_empty() else LEVELS
	return list[clampi(i, 0, list.size() - 1)]


## "1-3" style label for a level index: its number on its island (each island's levels numbered in order, 2D
## and 3D alike), else counted through the campaign's worlds.
func level_label(i := -1) -> String:
	if i < 0:
		i = level_index
	var on_island := island_label(level_path(i))
	if on_island != "":
		return on_island
	var n := i
	for w in WORLDS.size():
		var count: int = WORLDS[w].levels.size()
		if n < count:
			return "%d-%d" % [w + 1, n + 1]
		n -= count
	return str(i + 1)


## A level's number on its island ("3-6", "1-5"): the id of the island node that plays it, or "" for a level on
## no island (read from the islands' files once; numbers only, so a house or the vault gives "").
static var _island_labels := {}


func island_label(path: String) -> String:
	_read_islands()
	return str(_island_labels.get(path, ""))


## Each world's levels in island order (2D and 3D alike, by their numbers: "1-1" ... "1-7"); the vault and
## houses aren't numbered, so they're not in it. What a world's Speedrun runs through.
static var _world_runs: Array = []
## The islands' numbered levels that aren't in the campaign list (the 3D levels, and 2D ones such as 1-6), in
## world and island order: the level numbers past the campaign's (LEVELS.size() + k), so Race and Speedrun
## pick and play them by number like any other (online too).
static var _three_d: Array[String] = []
static var _three_d_world: Array[int] = []


func _read_islands() -> void:
	if not _island_labels.is_empty():
		return
	_island_labels["_"] = ""
	_world_runs.clear()
	_three_d.clear()
	_three_d_world.clear()
	for w in WORLDS.size():
		var run: Array = []
		var f := FileAccess.open(str(WORLDS[w].get("map", "res://maps/world_%d.json" % (w + 1))), FileAccess.READ)
		var d: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		if d is Dictionary:
			for n: Variant in (d as Dictionary).get("nodes", []):
				if n is Dictionary and str(n.get("type", "")) == "level" and str(n.get("id", "")).contains("-"):
					var path := str(n.get("level", ""))
					_island_labels[path] = str(n.get("id", ""))
					run.append([int(str(n.id).get_slice("-", 1)), path])
		run.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
		var paths: Array[String] = []
		for r: Array in run:
			var path: String = r[1]
			if LEVELS.has(path):
				paths.append(path)
			elif path != SECRET_LEVEL and _plays_as_level(path):
				paths.append(path)
				_three_d.append(path)
				_three_d_world.append(w)
		_world_runs.append(paths)


## (The game's own files, never a host's bundle: the list mustn't change with what a round happened to send.)
static func _own_json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null


static func _plays_as_level(path: String) -> bool:
	var d: Variant = _own_json(path)
	return d is Dictionary and (d as Dictionary).get("minigame") == null


## A 3D-only level (it starts in a 3D section and has no side-on part).
static func is_three_d_level(path: String) -> bool:
	var d: Variant = Content.json(path) if Content.exists(path) else null
	return d is Dictionary and str((d as Dictionary).get("start_section", "")) != "" and not (d as Dictionary).has("tiles")


## The islands' levels past the campaign list (see _three_d).
func island_levels() -> Array[String]:
	_read_islands()
	return _three_d


## Every level Race can pick: the campaign's, then the islands' 3D levels.
func race_count() -> int:
	return LEVELS.size() + island_levels().size()


## A world's Speedrun: its levels in island order, 3D ones too.
func world_run(w: int) -> Array:
	_read_islands()
	return _world_runs[w] if w >= 0 and w < _world_runs.size() else []


## The level number that plays `path` (a campaign level's, or past them a 3D level's); -1 if neither.
func index_of_path(path: String) -> int:
	if LEVELS.has(path):
		return LEVELS.find(path)
	var k := island_levels().find(path)
	return LEVELS.size() + k if k >= 0 else -1


## The lobby's modes in order: 0 campaign, 1 speedrun, 2 race, 3 remix, 4 Party Night, then PARTY_BASE + each party level.
const PARTY_BASE := 5


func mode_index() -> int:
	if speedrun:
		return 1
	if race:
		return 2
	if remix:
		return 3
	if party_night:
		return 4
	return PARTY_BASE + party if party >= 0 else 0


## Race mode's rules, added to a campaign level when it's played as a race (World).
func race_rules() -> Dictionary:
	return {"mode": "race", "time": 480}


## What the lobby's party pick `i` plays: its level, or with the 3D switch on (the "mode_3d" rule, the
## Game modes menu) its 3D version where it has one (the same file name with "_3d").
func party_path(i := -1) -> String:
	var list := party_levels()
	if i < 0:
		i = party
	if i < 0 or i >= list.size():
		return ""
	var path: String = list[i]
	if bool(rule("mode_3d")):
		var three := three_d_version(path)
		if three != "":
			return three
	return path


## The 3D version of party level `path` ("" if it has none yet).
static func three_d_version(path: String) -> String:
	var three := path.trim_suffix(".json") + "_3d.json"
	return three if ResourceLoader.exists(three) or FileAccess.file_exists(three) else ""


## The lobby's party levels: the Battle arenas, then every minigame.
static func party_levels() -> Array[String]:
	var out: Array[String] = BATTLE_ARENAS.duplicate()
	out.append_array(MINIGAMES)
	return out


## Campaign medals found so far, and how many there are.
func medals_found() -> Vector2i:
	var found := 0
	for key in LEVELS:
		found += medal_count(key)
	return Vector2i(found, LEVELS.size() * 3)


func all_medals() -> bool:
	var m := medals_found()
	return m.x >= m.y


## The world (0-based) campaign level `i` is in.
func world_of_level(i: int) -> int:
	if levels_override.is_empty() and i >= LEVELS.size() and i < race_count():
		return _three_d_world[i - LEVELS.size()]
	var n := i
	for w in WORLDS.size():
		if n < WORLDS[w].levels.size():
			return w
		n -= WORLDS[w].levels.size()
	return -1


func save_speedrun_best(world: int, seconds: float) -> void:
	speedrun_best[world] = seconds
	if not persist or host_stats != null:
		return
	var cfg := ConfigFile.new()
	var save_ok := open_save(cfg)  # (a file that won't read is never written over with just this part)
	cfg.set_value("progress", "speedrun_best", speedrun_best)
	if save_ok:
		write_save(cfg)


## Which world (1-based) a map belongs to; 0 for a map outside the campaign.
func world_number_of_map(path: String) -> int:
	for w in WORLDS.size():
		if str(WORLDS[w].get("map", "res://maps/world_%d.json" % (w + 1))) == path:
			return w + 1
	return 0


## The world maps' arrival cutscenes seen so far (seen_maps), saved.
func save_progress() -> void:
	if not persist or host_stats != null:
		return
	var cfg := ConfigFile.new()
	var save_ok := open_save(cfg)  # (a file that won't read is never written over with just this part)
	cfg.set_value("progress", "seen_maps", seen_maps)
	if save_ok:
		write_save(cfg)


func world_name(i := -1) -> String:
	if i < 0:
		i = level_index
	if levels_override.is_empty() and i >= LEVELS.size() and i < race_count():
		return str(WORLDS[world_of_level(i)].name)
	var n := i
	for w in WORLDS:
		if n < w.levels.size():
			return w.name
		n -= w.levels.size()
	return ""


## Seeds: each world has its own kind (in world order; their art is "seed_<kind>").
const SEED_KINDS := ["acorn", "pinecone", "pip", "ember", "cactus", "coconut", "date", "spore"]
const SEED_NAMES := ["Acorn", "Pinecone", "Pumpkin Pip", "Ember Seed", "Cactus Seed", "Coconut", "Date", "Glow Spore"]
const SEEDS_PER_HATCH := 25  # every this many seeds found hatches a pet
var seeds_hatched := 0       # how many times seeds have hatched on this save
## Seeds are each island's own currency, a set number to find (Seeds): the shop there sells its own pets for them.
## place (a level's file, or CoinKinds.place_of_map) -> bits: the seeds found there (the team's), by their n.
var seed_finds: Dictionary = {}
var seed_pets: Array = []        # the shop's pets the team has paid for (everyone's then: no one pays twice)
var seeds_due := false           # found since the last save (save_seeds, with the coins': PetGrowth.tick_save)
var _own_seeds = null            # an online guest's own [finds, pets, hatched], kept aside while it plays the host's game
## Each boss's own pet (Followers.BOSS_FROM on): beat the boss and everyone playing gets it.
const BOSS_PETS := {"boss_chicken": 87, "boss_blob": 88, "boss_golem": 89, "boss_phantom": 90, "boss_skeleton": 91,
	"boss_dragon": 92, "boss_bull": 93, "boss_captain": 94, "boss_pharaoh": 95, "boss_ufo": 96}


## A boss beaten: its pet joins everyone playing (saved). The pet's number, or -1 (none, or all had it).
func unlock_boss_pet(boss: String) -> int:
	var v := int(BOSS_PETS.get(boss, -1))
	if v < 0:
		return -1
	return v if find_for_all("pets", v) else -1
var stickers: Array = []     # the stickers collected on this save (Stickers.LIST ids), oldest first
var stickers_hidden: Array = []  # ...the ones taken off the lobby's wall (the rest are on it)
var sticker_spots: Dictionary = {}  # id -> [x, y, tilt]: where each is stuck (x, y: 0-1 of the screen)


## The sticker wall changed (shown, hidden, moved, shuffled): saved at once.
func save_stickers() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	var save_ok := open_save(cfg)  # (a file that won't read is never written over with just this part)
	cfg.set_value("progress", "stickers", stickers)
	cfg.set_value("progress", "stickers_hidden", stickers_hidden)
	cfg.set_value("progress", "sticker_spots", sticker_spots)
	if save_ok:
		write_save(cfg)


## A new sticker: `id`, or a random one not collected yet (special ones only by name). Saved at once.
## Returns its id ("" if there's nothing new to give).
func award_sticker(id := "") -> String:
	if id == "":
		var left: Array = Stickers.ids().filter(func(s: String) -> bool: return not stickers.has(s) and not Stickers.SPECIAL.has(s))
		if left.is_empty():
			return ""
		id = str(left[posmod(hash([stickers.size(), unlocked, seeds_total()]), left.size())])
	if stickers.has(id) or not Stickers.LIST.has(id):
		return ""
	stickers.append(id)  # (straight onto the wall: StickerBoard finds it a spot)
	save_stickers()
	return id


## How many levels have the badge of twist `id`.
func remix_count(id: String) -> int:
	var b := Remix.bit(id)
	var n := 0
	for k: Variant in remixes:
		n += int(int(remixes[k]) & b != 0)
	return n


func has_remix(key: String, id: String) -> bool:
	return int(remixes.get(key, 0)) & Remix.bit(id) != 0


## A level finished with twist `id`: true if its badge is new. (A guest's round counts it on the host's save.)
func earn_remix(key: String, id: String) -> bool:
	if key == "" or has_remix(key, id):
		return false
	remixes[key] = int(remixes.get(key, 0)) | Remix.bit(id)
	Achievements.add("remix_badges")
	if persist and host_stats == null:
		var cfg := ConfigFile.new()
		var save_ok := open_save(cfg)
		cfg.set_value("progress", "remixes", remixes)
		if save_ok:
			write_save(cfg)
	return true


var _own_remixes = null  # an online guest's own, kept aside while it plays the host's game

## Joined online: the host's save's badges (null: our own back).
func use_host_remixes(r: Variant) -> void:
	if r == null:
		if _own_remixes != null:
			remixes = _own_remixes
		_own_remixes = null
		return
	if _own_remixes == null:
		_own_remixes = remixes
	remixes = (r as Dictionary).duplicate()


## The levels Remix mode may play (indices, race_count's list): the ones cleared on this save.
func remix_levels() -> Array[int]:
	var out: Array[int] = []
	var st := progress()
	for i in race_count():
		if st.has(level_path(i)):
			out.append(i)
	return out


## A Party Night's games, picked at random: no game twice while there are others, and a mix goes 2D, 3D, 2D...
func pick_night(rng: RandomNumberGenerator) -> Dictionary:
	var games: Array[String] = []
	var bag: Array[String] = []
	for i in night_rounds:
		if bag.is_empty():
			bag = party_levels().duplicate()
		var g: String = bag.pop_at(rng.randi_range(0, bag.size() - 1))
		var three := three_d_version(g)
		if three != "" and (night_kind == "3d" or (night_kind == "mix" and (i + night_flip(rng, i)) % 2 == 1)):
			g = three
		games.append(g)
	return {games = games, at = 0, points = {}}


var _night_flip := 0

func night_flip(rng: RandomNumberGenerator, i: int) -> int:
	if i == 0:
		_night_flip = rng.randi_range(0, 1)
	return _night_flip


## Points for a game's places ([slot] best first): added to the night's.
func score_night(order: Array, winners: Array) -> Dictionary:
	var got := {}
	for i in order.size():
		var n := NIGHT_POINTS[i] if i < NIGHT_POINTS.size() else 1
		if winners.has(order[i]):
			n = NIGHT_POINTS[0]  # (a team, or a tie: first place for each)
		elif i == 0:
			n = NIGHT_POINTS[1]  # (nobody won it)
		got[int(order[i])] = n
		night.points[int(order[i])] = int(night.points.get(int(order[i]), 0)) + n
	return got


## The night's players, most points first (ties: the lower slot).
func night_order() -> Array[int]:
	var out: Array[int] = []
	for e in roster:
		out.append(int(e.slot))
	out.sort_custom(func(a: int, b: int) -> bool:
		var pa := int(night.points.get(a, 0))
		var pb := int(night.points.get(b, 0))
		return pa > pb if pa != pb else a < b)
	return out


## Which world (0-7, Session.WORLDS) a level is in (-1: none).
func world_index_of(key: String) -> int:
	for w in WORLDS.size():
		if (WORLDS[w].levels as Array).has(key):
			return w
	_read_islands()
	var k := _three_d.find(key)  # (an island's other levels, the 3D ones: that island's world)
	return _three_d_world[k] if k >= 0 else -1


## Which island (Session.WORLDS) a map is: by its file, else its name. -1 for one of your own.
func island_of_map(path: String, map_name := "") -> int:
	for w in WORLDS.size():
		if str(WORLDS[w].get("map", "res://maps/world_%d.json" % (w + 1))) == path:
			return w
	for w in WORLDS.size():
		if map_name != "" and str(WORLDS[w].get("name", "")) == map_name:
			return w
	return -1


## An island's seeds to spend: found there and in its levels (by the team) less what its pets cost so far.
func island_seeds(w: int) -> int:
	var n := island_found(w)
	for v: int in seed_pets:
		if Seeds.home(v) == maxi(w, 0):
			n -= Seeds.price(v)
	return maxi(n, 0)


## How many of an island's seeds have been found, out on it and in its levels.
func island_found(w: int) -> int:
	w = maxi(w, 0)
	var n := 0
	if w < Seeds.COUNTS.size():
		for place: String in Seeds.COUNTS[w]:
			n += mini(seed_count(place), int(Seeds.COUNTS[w][place]))
	return n


func has_seed(place: String, n: int) -> bool:
	return n >= 1 and n <= Seeds.MOST and int(seed_finds.get(place, 0)) & (1 << (n - 1)) != 0


func seed_count(place: String) -> int:
	return Seeds.count(int(seed_finds.get(place, 0)))


## Seed `n` found in `place`: true when it's a new one. Online every machine does it on the same tick, and a guest
## keeps it in its own save too. Saved with the coins (save_seeds).
func add_seed(place: String, n: int) -> bool:
	if place == "" or n < 1 or n > Seeds.MOST or has_seed(place, n):
		return false
	seed_finds[place] = int(seed_finds.get(place, 0)) | (1 << (n - 1))
	if _own_seeds is Array:
		_own_seeds[0][place] = int(_own_seeds[0].get(place, 0)) | (1 << (n - 1))
	seeds_due = true
	Achievements.add("seeds")
	return true


func save_seeds() -> void:
	if not seeds_due or not persist:
		return
	seeds_due = false
	var mine: Array = _own_seeds if _own_seeds is Array else [seed_finds, seed_pets, seeds_hatched]
	var cfg := ConfigFile.new()
	var save_ok := open_save(cfg)  # (a file that won't read is never written over with just this part)
	cfg.set_value("progress", "seed_finds", mine[0])
	cfg.set_value("progress", "seed_pets", mine[1])
	cfg.set_value("progress", "seed_hatches", mine[2])
	if save_ok:
		write_save(cfg)


## Online: a guest plays with the host's seeds (the same ones out on every machine), its own kept aside.
func use_host_seeds(finds: Dictionary, pets: Array, hatched: int) -> void:
	if _own_seeds == null:
		save_seeds()
		_own_seeds = [seed_finds, seed_pets, seeds_hatched]
	seed_finds = finds.duplicate()
	seed_pets = pets.duplicate()
	seeds_hatched = hatched


func restore_own_seeds() -> void:
	if _own_seeds is Array:
		save_seeds()
		seed_finds = _own_seeds[0]
		seed_pets = _own_seeds[1]
		seeds_hatched = int(_own_seeds[2])
	_own_seeds = null


## What a shop pet costs now: nothing once the team has paid for it (for whoever joins later).
func seed_price(v: int) -> int:
	return 0 if seed_pets.has(v) else Seeds.price(v)


## Shop pet `v`, paid for with its island's seeds, for everyone playing: seeds are the team's. False: not enough.
func buy_seed_pet(v: int, slot: int) -> bool:
	if island_seeds(Seeds.home(v)) < seed_price(v):
		return false
	if not seed_pets.has(v):
		seed_pets.append(v)
		seeds_due = true
	find_for_all("pets", v)
	add_pet(slot, v)
	save_seeds()
	return true


## The seed sheet for a level's world.
func seed_sheet(key: String) -> String:
	return "seed_" + str(SEED_KINDS[maxi(world_index_of(key), 0)])


## What a seed found in world `w` says: "Acorn!  (3 / 9)", of the ones in this place.
func seed_words(w: int, n: int, all: int) -> String:
	return "%s!  (%d / %d)" % [SEED_NAMES[clampi(w, 0, SEED_NAMES.size() - 1)], n, all]


func seeds_total() -> int:
	var n := 0
	for place: String in seed_finds:
		n += seed_count(place)
	return n


## Seeds found add up: every SEEDS_PER_HATCH hatches a pet (one someone playing hasn't met, if there is one) for everyone
## playing: never one of the shops' own, which the islands' seeds are counted out for. Returns the kinds hatched now.
func hatch_seeds() -> Array:
	var out: Array = []
	while seeds_total() >= (seeds_hatched + 1) * SEEDS_PER_HATCH:
		seeds_hatched += 1
		var pick := posmod(seeds_hatched * 13, Followers.CAGE_VARIANTS)
		for k in Followers.CAGE_VARIANTS:
			var v := posmod(k + seeds_hatched * 13, Followers.CAGE_VARIANTS)
			if roster.any(func(e: Dictionary) -> bool: return int(e.get("device", 0)) < BotBrain.DEVICE and not pets_of(int(e.slot)).has(v)):
				pick = v
				break
		for e in roster:
			if int(e.get("device", 0)) < BotBrain.DEVICE and not add_pet(int(e.slot), pick):
				PetGrowth.again(int(e.slot), pick)
		out.append(pick)
	if not out.is_empty():
		seeds_due = true
		save_seeds()
	return out


func has_medal(key: String, n: int) -> bool:
	return int(stats.get(key, {}).get("medals", 0)) & (1 << (n - 1)) != 0


## A crown found out on an island (a "medal" there: gold 1, silver 2, bronze 3), kept with the levels' crowns in
## `stats` under "isle:<its thing key>", so every count of crowns (the island's tally, the crown doors, the save's
## summary, the gold / silver / bronze crown hats) takes it in as it is.
const ISLE := "isle:"


func add_island_crown(key: String, n: int) -> void:
	_add_isle(key, {"medals": 1 << clampi(n - 1, 0, 2), "rescued": 0, "best": 0.0})


## An island's find, kept in `stats` (and saved), and online in the host's progress this machine plays too.
## Online, every machine takes a find on the same tick (map_things runs on everyone's input): the host keeps
## it in its own save, a guest in its own save as well (as its levels' crowns and seeds: it counts when it
## plays alone), and in its copy of the host's progress (host_stats), so the counters, which show the shared
## game, count it at once, as the host's do. Never read back into the sim from a guest's own `stats`.
func _add_isle(key: String, e: Dictionary) -> void:
	stats[ISLE + key] = e
	if host_stats is Dictionary:
		host_stats[ISLE + key] = e.duplicate()
	if not persist:
		return
	var cfg := ConfigFile.new()
	var save_ok := open_save(cfg)
	cfg.set_value("progress", "stats", stats)
	if save_ok:
		write_save(cfg)


## An island's crown found: taken for good. Online, by the host's progress only
## (what's out on the map is the sim's: the same on every machine, whatever a guest's own save has found).
func has_island_crown(key: String) -> bool:
	return int((progress().get(ISLE + key, {}) as Dictionary).get("medals", 0)) > 0


## Every crown found: the levels' and the islands', and the green crowns. Online, a guest counts the host's
## (the shared game's: its progress and green coins), as the doors that want crowns do.
func crowns_total() -> int:
	return green_crowns() + crowns_in(progress())


## The levels' and the islands' crowns in a progress dictionary (stats, or online the host's).
static func crowns_in(st: Dictionary) -> int:
	var n := 0
	for k: Variant in st:
		var e: Variant = st[k]
		if e is Dictionary:
			var m := int((e as Dictionary).get("medals", 0))
			n += int(m & 1 != 0) + int(m & 2 != 0) + int(m & 4 != 0)
	return n


# --- Green coins (CoinKinds): ten hidden in each level and on each island ---

## place (a level's file, or CoinKinds.place_of_map: "isle:" + a map's) -> bits: the green coins found there
## (bit n - 1, n 1..10), and GREEN_CROWN_BIT once its green crown has been taken. Saved as they're found.
var greens: Dictionary = {}
const GREEN_CROWN_BIT := 1 << 10
var _own_greens = null  # an online guest's own, kept aside while it plays the host's game


func green_bits(place: String) -> int:
	return int(greens.get(place, 0))


func has_green(place: String, n: int) -> bool:
	return n >= 1 and n <= CoinKinds.GREEN_PER_PLACE and green_bits(place) & (1 << (n - 1)) != 0


func green_count(place: String) -> int:
	var c := 0
	for i in CoinKinds.GREEN_PER_PLACE:
		c += int(green_bits(place) & (1 << i) != 0)
	return c


## Green coin `n` found in `place`: true when it's a new one (and it's saved).
func add_green(place: String, n: int) -> bool:
	if place == "" or n < 1 or n > CoinKinds.GREEN_PER_PLACE or has_green(place, n):
		return false
	greens[place] = green_bits(place) | (1 << (n - 1))
	_save_greens()
	_keep_own_green(place, 1 << (n - 1))
	return true


func has_green_crown(place: String) -> bool:
	return green_bits(place) & GREEN_CROWN_BIT != 0


func add_green_crown(place: String) -> void:
	if place == "" or has_green_crown(place):
		return
	greens[place] = green_bits(place) | GREEN_CROWN_BIT
	_save_greens()
	_keep_own_green(place, GREEN_CROWN_BIT)


## (a guest's own save keeps what's found in the host's game too: see find_for_all)
func _keep_own_green(place: String, bit: int) -> void:
	if _own_greens is Dictionary:
		_own_greens[place] = int(_own_greens.get(place, 0)) | bit
		_save_own("progress", "greens", _own_greens)


func green_crowns() -> int:
	var n := 0
	for k in greens:
		n += int(int(greens[k]) & GREEN_CROWN_BIT != 0)
	return n


func _save_greens() -> void:
	if not persist or host_stats != null:
		return  # (tests; online guests play the host's game)
	var cfg := ConfigFile.new()
	var save_ok := open_save(cfg)
	cfg.set_value("progress", "greens", greens)
	if save_ok:
		write_save(cfg)


# --- Faith (MapFaith): the verse scrolls, Fruit of the Spirit and Armor of God found, the Deceiver beaten, and
# each player's light and dark deeds, with the burden of a dark deed not yet repented. Saved as it changes;
# online, the host's (the same on every machine: it changes the game).
#   scrolls {island's map or level's file: bits}, fruit bits, armor bits, deceiver / chest 0-1, deeds {slot: [light, dark]},
#   burden {slot: [repented 0-1, a good deed since 0-1]}
var faith: Dictionary = {}
## The level now being played, as the party came into it from an island: "light", "dark" (all burdened), or "".
var level_realm := ""
var _own_faith = null


## The day's clock (0 midnight .. 0.5 noon .. 1), in Session.faith so the host's is everyone's online. The sim moves
## it on (World and WorldMap ticks): a whole day is DAY_LENGTH seconds of play. At night (7 PM - 5 AM, with dusk
## and dawn round them for the look: DayNight) a level's Dark version is the one you go into.
const DAY_LENGTH := 960.0

## Light and Dark coins (World: three of each in every level, each version its own): found, per level.
## Bits 0-2 the Light coins, 3-5 the Dark ones. In Session.faith, so the host's online.
func realm_coin(place: String, dark: bool, n: int) -> bool:
	return place != "" and int((faith.get("realm_coins", {}) as Dictionary).get(place, 0)) & (1 << ((3 if dark else 0) + n - 1)) != 0


func add_realm_coin(place: String, dark: bool, n: int) -> void:
	if place == "":
		return
	var all: Dictionary = faith.get("realm_coins", {})
	all[place] = int(all.get(place, 0)) | (1 << ((3 if dark else 0) + n - 1))
	faith["realm_coins"] = all
	_save_faith()


func realm_coins_found(place: String, dark: bool) -> int:
	var c := 0
	for i in 3:
		c += int(realm_coin(place, dark, i + 1))
	return c


## The "experimental" rule: the Day and Night and Light and Dark update (the clock, the levels' versions and their
## look, each player's circle and orb, Light and Dark coins, the dark bubble). Off: none of it; the blessings,
## verses, chapels, deeds and the story stay. Online, the host's.
func experimental() -> bool:
	return bool(rule("experimental"))


func day_clock() -> float:
	return float(faith.get("clock", 0.32))


func day_tick(dt: float) -> void:
	if not experimental():
		return
	faith["clock"] = fposmod(day_clock() + dt / DAY_LENGTH, 1.0)


func is_night() -> bool:
	if not experimental():
		return false
	var h := day_clock() * 24.0
	return h >= 19.0 or h < 5.0


func clock_text() -> String:
	var m := int(day_clock() * 24.0 * 60.0)
	var h := m / 60
	return "%d:%02d %s" % [12 if h % 12 == 0 else h % 12, m % 60, "AM" if h < 12 else "PM"]


func faith_bit(key: String, i: int) -> bool:
	return int(faith.get(key, 0)) & (1 << i) != 0


func faith_set_bit(key: String, i: int) -> void:
	faith[key] = int(faith.get(key, 0)) | (1 << i)
	_save_faith()
	if _own_faith is Dictionary:  # (a guest's own save keeps it too: see find_for_all)
		_own_faith[key] = int(_own_faith.get(key, 0)) | (1 << i)
		_save_own("progress", "faith", _own_faith)


func faith_count(key: String, n: int) -> int:
	var c := 0
	for i in n:
		c += int(faith_bit(key, i))
	return c


## The fruit of the Spirit and the pieces of the Armor of God found, of all fifteen: counted together on the HUD.
func faith_gifts() -> String:
	return "%d/%d" % [faith_count("fruit", MapFaith.FRUITS.size()) + faith_count("armor", MapFaith.ARMOR.size()),
		MapFaith.FRUITS.size() + MapFaith.ARMOR.size()]


func faith_armor(i: int) -> bool:
	return faith_bit("armor", i)


func faith_flag(key: String) -> bool:
	return int(faith.get(key, 0)) != 0


func faith_set_flag(key: String) -> void:
	faith[key] = 1
	_save_faith()


func faith_scroll(island: String, k: int) -> bool:
	return int((faith.get("scrolls", {}) as Dictionary).get(island, 0)) & (1 << k) != 0


func faith_add_scroll(island: String, k: int) -> void:
	var s: Dictionary = faith.get("scrolls", {})
	s[island] = int(s.get(island, 0)) | (1 << k)
	faith["scrolls"] = s
	_save_faith()
	if _own_faith is Dictionary:  # (a guest's own save keeps it too: see find_for_all)
		var own: Dictionary = _own_faith.get("scrolls", {})
		own[island] = int(own.get(island, 0)) | (1 << k)
		_own_faith["scrolls"] = own
		_save_own("progress", "faith", _own_faith)


## Every verse scroll there is: six on an island (MapFaith places them), two in a level ("scroll" in its file).
const ISLE_SCROLLS := 6
const LEVEL_SCROLLS := 2


## How many of a place's scrolls are found (`place`: an island's map, or a level's file).
func scrolls_in(place: String, of := 8) -> int:
	var n := 0
	for i in of:
		n += int(faith_scroll(place, i))
	return n


func faith_scrolls() -> int:
	var n := 0
	for w in WORLDS.size():
		n += scrolls_in(str(MapScreen.LAYOUT.keys()[w]), ISLE_SCROLLS)
	for l in LEVELS:
		n += scrolls_in(l, LEVEL_SCROLLS)
	return n


func faith_scrolls_all() -> int:
	return WORLDS.size() * ISLE_SCROLLS + LEVELS.size() * LEVEL_SCROLLS


## [light, dark] deeds of `slot`.
func faith_deeds(slot: int) -> Array:
	return (faith.get("deeds", {}) as Dictionary).get(slot, [0, 0])


## A deed: light (good) or dark (a sin). A dark one leaves a burden until they repent and do something good.
func faith_deed(slot: int, light: bool) -> void:
	var deeds: Dictionary = faith.get("deeds", {})
	var d: Array = (deeds.get(slot, [0, 0]) as Array).duplicate()
	d[0 if light else 1] = int(d[0 if light else 1]) + 1
	deeds[slot] = d
	faith["deeds"] = deeds
	var burden: Dictionary = faith.get("burden", {})
	if not light:
		burden[slot] = [0, 0]
	elif burden.has(slot):
		burden[slot] = [int(burden[slot][0]), 1]
		if int(burden[slot][0]) == 1:
			burden.erase(slot)
	faith["burden"] = burden
	_save_faith()


## (Burdens - and lifting them by praying at a chapel - are the experimental update's: off, a sin is still counted
## (the achievements' Faith tab), but it weighs on nothing.)
func faith_burdened(slot: int) -> bool:
	return experimental() and (faith.get("burden", {}) as Dictionary).has(slot)


## What to say after a sin: off the experimental rule, the promise of forgiveness; on it, the way back to the Light.
func faith_after_sin() -> String:
	return "Repent at a chapel, then do something good - the light is always greater." if experimental() \
		else "\"If we confess our sins to him, he is faithful and just to forgive us our sins.\" - 1 John 1:9"


func faith_repented(slot: int) -> bool:
	return faith_burdened(slot) and int(faith.burden[slot][0]) == 1


## Prayed at a chapel with a burden: repented (forgiven once they've also done something good).
func faith_repent(slot: int) -> void:
	var burden: Dictionary = faith.get("burden", {})
	if not burden.has(slot):
		return
	burden[slot] = [1, int(burden[slot][1])]
	if int(burden[slot][1]) == 1:
		burden.erase(slot)
	faith["burden"] = burden
	_save_faith()


func _save_faith() -> void:
	if not persist or host_stats != null:
		return  # (tests; online guests play the host's game)
	var cfg := ConfigFile.new()
	var save_ok := open_save(cfg)
	cfg.set_value("progress", "faith", faith)
	if save_ok:
		write_save(cfg)


func use_host_faith(f: Dictionary) -> void:
	if _own_faith == null:
		_own_faith = faith
	faith = f.duplicate(true)


func restore_own_faith() -> void:
	if _own_faith is Dictionary:
		faith = _own_faith
	_own_faith = null


## Online: a guest plays with the host's green coins (the same ones out on every machine), its own kept aside.
func use_host_greens(g: Dictionary) -> void:
	if _own_greens == null:
		_own_greens = greens
	greens = g.duplicate()


func restore_own_greens() -> void:
	if _own_greens is Dictionary:
		greens = _own_greens
	_own_greens = null


func medal_count(key: String) -> int:
	var m := int(stats.get(key, {}).get("medals", 0))
	return int(m & 1 != 0) + int(m & 2 != 0) + int(m & 4 != 0)


## Record a finished run and unlock the next level.
func complete_level(key: String, medals: Array, rescued: int, time: float) -> void:
	save_economy()
	if key != "":
		var s: Dictionary = stats.get(key, {"medals": 0, "rescued": 0, "best": 0.0})
		var bits := int(s.medals)
		for i in medals.size():
			if medals[i]:
				bits |= 1 << i
		s.medals = bits
		s.rescued = maxi(int(s.rescued), rescued)
		s.best = time if float(s.best) <= 0.0 else minf(float(s.best), time)
		stats[key] = s
		if twist == "":
			unlocked = maxi(unlocked, mini(level_index + 2, level_count()))
		else:  # (Remix mode: a level already cleared, from the longer list)
			Achievements.add("remix_clears")
		Achievements.add("clears")
		_count_bot_clear()
		var medals_found := 0
		for k in stats:
			medals_found += medal_count(k)
		Achievements.reach("medals", medals_found)
		if key == SECRET_LEVEL:
			Achievements.add("world_secret")
		for w in WORLDS:  # the last level of a world with a "key" clears that world
			if w.has("key") and (w.levels as Array).back() == key:
				Achievements.add("world_" + str(w.key))
	if not persist:
		return
	var cfg := ConfigFile.new()
	var save_ok := open_save(cfg)  # (a file that won't read is never written over with just this part)
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.set_value("progress", "stats", stats)
	if save_ok:
		write_save(cfg)


## Which of COLORS that player has (color_of gives the Color itself).
func color_index_of(slot: int) -> int:
	for e in roster:
		if int(e.slot) == slot:
			return int(e.color)
	return 0


## Player names (the lobby's NameEditor): at most NAME_MAX printable characters.
const NAME_MAX := 12


static func clean_name(s: String) -> String:
	var out := ""
	for ch in s.strip_edges():
		var c := ch.unicode_at(0)
		if c >= 32 and c < 127:
			out += ch
	return out.strip_edges().left(NAME_MAX)


## What a player's nametag says: their name, or "P1".
## The first person playing: who counts as P1 for what only P1 does. (P1 dropping out and coming back in with bots about
## comes back as the last of them, P9 say: they're still the one who steers.) Slot 0 when there's only bots.
func lead_slot() -> int:
	var out := 999
	for e in roster:
		if int(e.get("device", 0)) < BotBrain.DEVICE:
			out = mini(out, int(e.slot))
	return out if out < 999 else 0


## Nobody real is playing: only bots are left, and they play on (BotCaptain).
func only_bots() -> bool:
	return not roster.is_empty() and roster.all(func(e: Dictionary) -> bool: return int(e.get("device", 0)) >= BotBrain.DEVICE)


## Whether whoever is in `slot` is a bot (its roster device is a bot's).
func is_bot_slot(slot: int) -> bool:
	for e in roster:
		if int(e.slot) == slot:
			return int(e.get("device", 0)) >= BotBrain.DEVICE
	return false


## The online host's own player (not a bot): the lobby's crown goes by their name in play too.
func is_host_slot(slot: int) -> bool:
	if not Net.is_online():
		return false
	for e in roster:
		if int(e.slot) == slot:
			return int(e.get("peer", 0)) == 1 and int(e.get("device", 0)) < BotBrain.DEVICE
	return false


## A name tag's text marked with the host's crown (MapTags draws the crown where this leads).
const CROWN_MARK := "\uE000"


func tag_of(slot: int) -> String:
	for e in roster:
		if int(e.slot) == slot:
			var n := clean_name(str(e.get("name", "")))
			if n != "":
				return n
	return "P%d" % (slot + 1)


## The name a controller used last on this machine ("" if none).
func saved_name(device: int) -> String:
	return clean_name(str((settings.get("names", {}) as Dictionary).get(Bindings.profile(device), "")))


func save_name(device: int, n: String) -> void:
	var names: Dictionary = (settings.get("names", {}) as Dictionary).duplicate()
	if n == "":
		names.erase(Bindings.profile(device))
	else:
		names[Bindings.profile(device)] = n
	if persist:
		set_setting("names", names)
	else:
		settings["names"] = names


# --- what this machine remembers between runs (settings "players" and "wear") ----

## What a lobby entry has on: hat, name, costume, trail.
func wear_of_entry(slot: int, e: Dictionary) -> Dictionary:
	return {hat = int(e.get("hat", -1)), name = clean_name(str(e.get("name", ""))), costume = costume_of(slot), trail = trail_of(slot),
		pets = (owned_of(slot).get("pets_on", []) as Array).duplicate(), favs = (owned_of(slot).get("favs", []) as Array).duplicate()}


## A saved player (the Look menu's) brings what it has on into this save: that hat, costume, trail
## and those pets are this save's from now on - just those; everything else is found here as usual.
func grant_worn(slot: int, wear: Dictionary) -> void:
	var o: Dictionary = owned_of(slot).duplicate(true)
	var hat := int(wear.get("hat", -1))
	if hat >= 0 and not hats_for(slot).has(hat):
		var hats: Array = o.get("hats", [])
		hats.append(Hats.id_of(hat))
		o.hats = hats
	var costume := str(wear.get("costume", ""))
	if costume != "" and not (o.get("costumes", []) as Array).has(costume):
		var cs: Array = o.get("costumes", [])
		cs.append(costume)
		o.costumes = cs
	var trail := str(wear.get("trail", ""))
	if trail != "" and not (o.get("trails", []) as Array).has(trail):
		var ts: Array = o.get("trails", [])
		ts.append(trail)
		o.trails = ts
	var pets: Array = o.get("pets", [])
	for v in wear.get("pets", []):
		if not pets.has(int(v)):
			pets.append(int(v))
	o.pets = pets
	o.pets_on = Followers.once(wear.get("pets", []))
	set_owned(slot, o)
	if not (o.pets_on as Array).is_empty():
		parade[slot] = (o.pets_on as Array).duplicate()


## The lobby as it is now: each local player's look and outfit, by their place among
## this machine's players, and what each preset colour is wearing.
func remember_players(lobby: Array, peer: int) -> void:
	var players: Dictionary = (settings.get("players", {}) as Dictionary).duplicate(true)
	var wear: Dictionary = (settings.get("wear", {}) as Dictionary).duplicate(true)
	var local := 0
	for slot in lobby.size():
		var e: Dictionary = lobby[slot]
		if int(e.peer) != peer or BotBrain.is_bot(int(e.device)):
			continue
		var outfit := wear_of_entry(slot, e)
		var entry := outfit.duplicate()
		entry.color = int(e.color)
		entry.look = e.get("look", {})
		entry.team = int(e.get("team", 0))
		players[str(local)] = entry
		if int(e.color) < COLORS.size():
			wear[str(int(e.color))] = outfit
		local += 1
	_update_saved_players(lobby, peer)
	if players == settings.get("players") and wear == settings.get("wear"):
		return
	settings["players"] = players
	settings["wear"] = wear
	save_settings()


## A saved player someone's playing as (their look has its name) keeps up with what they have on.
func _update_saved_players(lobby: Array, peer: int) -> void:
	if not persist:
		return
	var saved := LookEditor.saved()
	var changed := false
	for slot in lobby.size():
		var e: Dictionary = lobby[slot]
		if int(e.peer) != peer or BotBrain.is_bot(int(e.device)) or (e.get("look", {}) as Dictionary).is_empty():
			continue
		var n := str(e.look.get("name", ""))
		for k in saved.size():
			if str(saved[k].name) == n:
				var w := wear_of_entry(slot, e)
				if saved[k].get("wear", {}) != w:
					saved[k].wear = w
					changed = true
	if changed:
		LookEditor._store(saved)


## What this machine's `local`th player had on last ({} if nothing). Off in tests,
## unless one's looking at this very thing, so nothing leaks in from a real save.
func remembered_player(local: int) -> Dictionary:
	if not persist and not memory_test:
		return {}
	return (settings.get("players", {}) as Dictionary).get(str(local), {})


## What a preset colour had on last ({} if it's never been worn).
func remembered_wear(color: int) -> Dictionary:
	if not persist and not memory_test:
		return {}
	return (settings.get("wear", {}) as Dictionary).get(str(color), {})


## `slot`'s own camera zoom (the "cam_zoom" setting, -100% to 100%), -1 the shared one: a camera everyone here
## shares (a 2D level, the island before it splits) uses that; a player's own splitscreen view uses theirs.
func zoom_of(slot := -1) -> float:
	var v: Variant = settings.get("cam_zoom", 0.0)
	if slot >= 0:
		v = (settings.get("cam_zoom_by", {}) as Dictionary).get(str(slot), v)
	return clampf(float(v), -1.0, 1.0)


## The same while it's still being pinched (TouchPad): shown at once, saved when the fingers lift (set_zoom).
func zoom_live(slot: int, v: float) -> void:
	var by: Dictionary = settings.get("cam_zoom_by", {})
	if not by.has(str(slot)):
		by = by.duplicate()
		for e in roster:
			by[str(int(e.slot))] = zoom_of(int(e.slot))
	by[str(slot)] = v
	settings["cam_zoom_by"] = by
	settings["cam_zoom"] = v


## Sets `slot`'s zoom (-1: just the shared one). The shared one follows the last change made here, and everyone
## else playing here keeps what they had: P1 zooming never changes P2's own view.
func set_zoom(slot: int, v: float) -> void:
	if slot >= 0:
		var by: Dictionary = (settings.get("cam_zoom_by", {}) as Dictionary).duplicate()
		var shared := zoom_of(-1)
		for e in roster:
			if not by.has(str(int(e.slot))):
				by[str(int(e.slot))] = shared
		by[str(slot)] = v
		settings["cam_zoom_by"] = by
	set_setting("cam_zoom", v)


## Puts on the costume and trail of an outfit, if `slot` owns them, and brings back its player's favourites
## (Favourites: they go with the player - a colour or a saved player - like what they wear).
func put_on(slot: int, outfit: Dictionary) -> void:
	var o: Dictionary = owned_of(slot).duplicate(true)
	var costume := str(outfit.get("costume", ""))
	var trail := str(outfit.get("trail", ""))
	var changed := false
	if outfit.get("favs") is Array and outfit.favs != o.get("favs", []):
		o.favs = (outfit.favs as Array).duplicate()
		changed = true
	if (costume == "" or owns_costume(slot, costume)) and str(o.get("costume", "")) != costume:
		o.costume = costume
		changed = true
	if (trail == "" or owns_trail(slot, trail)) and str(o.get("trail", "")) != trail:
		o.trail = trail
		changed = true
	if changed:
		set_owned(slot, o)


## The costume after the one `slot` wears, among none and the ones they own. Returns it.
func cycle_costume(slot: int, dir: int) -> String:
	var options: Array = [""]
	options.append_array(costumes_of(slot))
	var id := str(options[wrapi(maxi(options.find(costume_of(slot)), 0) + dir, 0, options.size())])
	var o: Dictionary = owned_of(slot).duplicate(true)
	o.costume = id
	set_owned(slot, o)
	return id


## The same for trails.
func cycle_trail(slot: int, dir: int) -> String:
	var options: Array = [""]
	options.append_array(trails_of(slot))
	var kind := str(options[wrapi(maxi(options.find(trail_of(slot)), 0) + dir, 0, options.size())])
	var o: Dictionary = owned_of(slot).duplicate(true)
	o.trail = kind
	set_owned(slot, o)
	return kind


## A name for a copy of something called `base`: "Bot 1" gives "Bot 2", or the next number nobody in `taken` has.
static func copy_name(base: String, taken: Array) -> String:
	var stem := base.strip_edges()
	while stem != "" and (stem[-1] >= "0" and stem[-1] <= "9" or stem[-1] == " "):
		stem = stem.left(stem.length() - 1)
	if stem == "":
		return base
	for n in range(2, 1000):
		var tail := " %d" % n
		var name := stem.left(NAME_MAX - tail.length()) + tail
		if not taken.has(name):
			return name
	return base


func hat_of(slot: int) -> int:
	for e in roster:
		if int(e.slot) == slot:
			return int(e.get("hat", -1))
	return -1


## That player's hat steps to the next one they can wear (or none).
func cycle_hat(slot: int, dir: int) -> int:
	for e in roster:
		if int(e.slot) == slot:
			e.hat = next_hat(slot, int(e.get("hat", -1)), dir)
			return int(e.hat)
	return -1


## The hat after `current` (dir +1 / -1) among the ones `slot` can wear, with "none" first.
func next_hat(slot: int, current: int, dir: int) -> int:
	var options: Array[int] = [-1]
	options.append_array(hats_for(slot))
	var at := options.find(current)
	return options[wrapi((at if at >= 0 else 0) + dir, 0, options.size())]


## That player's colour steps to the next one (dir +1 / -1) that nobody else
## playing has. Returns the new colour, or -1 when every other colour is taken.
func cycle_color(slot: int, dir: int) -> int:
	var taken := {}
	var mine: Dictionary = {}
	for e in roster:
		if int(e.slot) == slot:
			mine = e
		else:
			taken[int(e.color)] = true
	if mine.is_empty():
		return -1
	for k in range(1, COLORS.size()):
		var c := wrapi(int(mine.color) + dir * k, 0, COLORS.size())
		if not taken.has(c):
			mine.color = c
			return c
	return -1


## Someone drops out. Slots stay 0..n-1, so everyone after them moves up one,
## taking their lives, sprouts and stored power-ups along. Returns old -> new slot.
## Clearing a level with bots along counts for a few achievements.
func _count_bot_clear() -> void:
	var bots := roster.filter(func(e: Dictionary) -> bool: return BotBrain.is_bot(int(e.get("device", 0))))
	if bots.is_empty():
		return
	Achievements.add("bot_clears")
	if bots.any(func(e: Dictionary) -> bool: return int(e.get("bot_skill", 5)) <= 2):
		Achievements.add("clumsy_clears")
	Achievements.reach("pro_bots", bots.filter(func(e: Dictionary) -> bool: return int(e.get("bot_skill", 5)) == 9).size())


## A bot's owners (BotBrain.answers_to) after slots moved. The last one gone: it's public.
func remap_owners(owners: int, remap: Dictionary) -> int:
	var moved := 0
	for s in remap:
		if owners & (1 << int(s)) != 0:
			moved |= 1 << int(remap[s])
	return moved


## Which of these entries (the roster, the lobby) are bots, in order.
static func seats_of(list: Array) -> Array[bool]:
	var out: Array[bool] = []
	for e: Dictionary in list:
		out.append(BotBrain.is_bot(int(e.device)))
	return out


## Seat `gone` empties and whoever sits after it moves up one (`bots`: has each seat a bot in it, in order). Wardrobes, wallets
## and storage are kept by seat: each bot takes its own along, people's stay in the order they sit in (the second person here has
## the second person's), and what's left over waits in the last seat, for whoever's next to join.
func move_things(gone: int, bots: Array[bool]) -> void:
	if gone < 0 or gone >= bots.size() or not bots.has(true):
		return
	var people: Array[int] = []
	for s in bots.size():
		if not bots[s]:
			people.append(s)
	var whose: Array[int] = []  # (whose things each seat has from now on)
	var next := 0
	for s in bots.size():
		if s == gone:
			continue
		whose.append(s if bots[s] else people[next])
		next += int(not bots[s])
	whose.append(gone if bots[gone] else people[-1])
	for d: Dictionary in [owned, wallets, storage]:
		var was := d.duplicate()
		for s in whose.size():
			if was.has(whose[s]):
				d[s] = was[whose[s]]
			else:
				d.erase(s)
	save_economy()


func drop_from_roster(slot: int) -> Dictionary:
	move_things(slot, seats_of(roster))
	var keep: Array[Dictionary] = []
	for e in roster:
		if int(e.slot) != slot:
			keep.append(e)
	var remap := {}
	for i in keep.size():
		remap[int(keep[i].slot)] = i
		keep[i].slot = i
	for e in keep:
		if e.has("bot_owners"):
			e.bot_owners = remap_owners(int(e.bot_owners), remap)
		if e.has("bot_traits"):
			e.bot_traits = BotBrain.moved_follow(int(e.bot_traits), remap)
	roster = keep
	for dict: Dictionary in [parade, next_powers, lives, map_powers, night.get("points", {})]:
		var moved := {}
		for k in dict:
			if remap.has(int(k)):
				moved[remap[int(k)]] = dict[k]
		dict.clear()
		dict.merge(moved)
	for row: Array in map_stacks:
		for i in range(row.size() - 1, -1, -1):
			if remap.has(int(row[i][0])):
				row[i] = [remap[int(row[i][0])], row[i][1]]
			else:
				row.remove_at(i)
	return remap


## The lobby's first pick: a level on the world you were last on (that spot's
## own level if it was one), as long as it's unlocked.
func continue_level() -> int:
	if not persist or last_spot.is_empty():
		return clampi(level_index, 0, unlocked - 1)  # (a fresh save: World 1)
	var map := str(last_spot.get("map", ""))
	var m := MapData.load_file(map)
	if m != null:
		var n := m.node(str(last_spot.get("node", "")))
		var i := LEVELS.find(str(n.get("level", "")))
		if i >= 0 and i < unlocked:
			return i
	for i in mini(unlocked, LEVELS.size()):
		if map_for_level(i) == map:
			return i
	return level_index


## Where a round on `map` starts from the lobby: back at the remembered node.
func continue_return(map: String) -> Dictionary:
	if persist and str(last_spot.get("map", "")) == map:
		return {"map": map, "node": str(last_spot.get("node", "start"))}
	return {}


func has_next_level() -> bool:
	return level_index + 1 < level_count()


func color_of(slot: int) -> Color:
	for p in roster:
		if p.slot == slot:
			return look_color(p.color)
	return Color.WHITE


## The look at colour index `i` (a preset, or a player's own look).
func look(i: int) -> Dictionary:
	if custom_looks.has(i):
		return custom_looks[i]
	if _preset_looks.is_empty():
		for c in COLORS.size():
			var metal := c in METAL_COLORS
			_preset_looks.append({color = COLORS[c], metallic = 1.0 if metal else 0.0,
				roughness = METAL_ROUGHNESS if metal else PAINT_ROUGHNESS, emissive = 0.0, name = COLOR_NAMES[c]})
	return _preset_looks[posmod(i, COLORS.size())]


func look_color(i: int) -> Color:
	return look(i).color


func look_name(i: int) -> String:
	return str(look(i).name)


## A look as it may arrive from the network or a save file: every field there,
## typed and in range.
static func clean_look(l: Dictionary) -> Dictionary:
	var c: Variant = l.get("color", Color.WHITE)
	var out := {color = c if c is Color else Color.WHITE, metallic = clampf(float(l.get("metallic", 0.0)), 0.0, 1.0),
		roughness = clampf(float(l.get("roughness", PAINT_ROUGHNESS)), 0.0, 1.0),
		emissive = clampf(float(l.get("emissive", 0.0)), 0.0, 2.0), name = str(l.get("name", "Custom")).left(16)}
	if l.get("wear") is Dictionary:
		out.wear = plain(l.wear)  # (a saved look's name and cosmetics)
	return out


func set_custom_look(i: int, l: Dictionary) -> void:
	var clean := clean_look(l)
	if custom_looks.get(i, {}) == clean:
		return
	custom_looks[i] = clean
	look_changed.emit(i)


## Lobby or roster entries ({color, look?}) put their own looks in the table.
func sync_looks(entries: Array) -> void:
	for e: Dictionary in entries:
		var l: Dictionary = e.get("look", {})
		if not l.is_empty() and int(e.color) >= COLORS.size():
			set_custom_look(int(e.color), l)
