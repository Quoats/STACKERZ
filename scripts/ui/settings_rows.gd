class_name SettingsRows

## The player options as menu rows, shared by the pause menu (controller) and
## the lobby's settings panel (mouse). Values live in Session.settings.

## Two pages: everyday Settings (this machine: sound, screen, controls) and Game rules (how the game
## plays: PvP, teams...). `group` says which page lines() / count() / change() work on.
const SETTING_KEYS: Array[String] = ["volume", "music", "sfx", "ambience", "read_aloud", "ui_size",
	"touch_controls", "touch_size", "touch_alpha", "stick_pound", "stick_jump", "double_tap_sprint", "wii_tilt", "separate_keyboards", "cam_p1", "cam_p2", "cam_p3", "cam_p4", "auto_update"]
## Graphics: the screen and the look - Quality sets every part's style at once (Styles), each part can then
## be set on its own, and Performance mode draws far things in a lighter style (3D near, ink, pixel far).
const GRAPHICS_KEYS: Array[String] = ["quality", "players_style", "hats_style", "pets_style", "enemies_style", "items_style", "hud_style", "art_style",
	"models", "performance", "render_scale", "lighting", "shadows", "cam_zoom", "shake", "rumble", "chat_bubbles", "bot_list", "fullscreen", "allow_portrait"]
const RULE_KEYS: Array[String] = ["pvp", "teams", "team_stack", "coin_drop", "player_collision", "lives", "spin_kills", "enemies_follow", "offscreen_ko", "infinite_lives", "idle_dances", "any_start", "anti_grav", "experimental"]
## Both, in page order (the lobby's panel shows them all).
const KEYS: Array[String] = ["volume", "music", "sfx", "ambience", "read_aloud", "ui_size",
	"touch_controls", "touch_size", "touch_alpha", "stick_pound", "stick_jump", "double_tap_sprint", "wii_tilt", "separate_keyboards", "cam_p1", "cam_p2", "cam_p3", "cam_p4", "auto_update",
	"quality", "players_style", "hats_style", "pets_style", "enemies_style", "items_style", "hud_style", "art_style",
	"models", "performance", "render_scale", "lighting", "shadows", "cam_zoom", "shake", "rumble", "chat_bubbles", "bot_list", "fullscreen", "allow_portrait",
	"pvp", "teams", "team_stack", "coin_drop", "player_collision", "lives", "spin_kills", "enemies_follow", "offscreen_ko", "infinite_lives", "idle_dances", "any_start", "anti_grav", "experimental"]
const TITLES := {"settings": "Settings", "rules": "Game rules", "graphics": "Graphics"}
## A pause menu's option -> its page.
const PAGES := {"Settings": "settings", "Game rules": "rules", "Graphics": "graphics"}
static var group := "settings"
static var _who := -1  # (whose rows: the camera zoom row is each player's own, Session.zoom_of)


## A row's name: on a phone without the keyboard keys in it (a phone has no keyboard).
static func label(k: String) -> String:
	var t := str(LABELS.get(k, k))
	if Session.phone_web():
		t = t.replace(" (keys: - and +)", "").replace(" (F11)", "")
	return t


static func keys() -> Array[String]:
	return RULE_KEYS if group == "rules" else (GRAPHICS_KEYS if group == "graphics" else SETTING_KEYS)


static func title() -> String:
	return TITLES.get(group, "Settings")
const LABELS := {"volume": "Volume (everything)", "music": "Music", "sfx": "Sound effects", "ambience": "Ambience",
	"read_aloud": "Read verses aloud (the computer's own voice)",
	"cam_zoom": "Camera zoom: closer on your own player, or below 0% further out (keys: - and +)",
	"ui_size": "UI size: menus and HUD (Auto: bigger on phones)",
	"render_scale": "3D resolution (Auto: lower when it's slow, in a browser)",
	"shake": "Screen shake", "rumble": "Controller rumble", "chat_bubbles": "Chat bubbles over players when they chat", "bot_list": "The players list down the side of the screen", "lighting": "Lighting effects (next level)",
	"lives": "Lives + bubbles (next level)", "pvp": "PvP: players can hurt each other",
	"teams": "Teams: pick a side (teammates can't hurt each other)",
	"team_stack": "Team Stack: only stack up with your own team (with Teams on)",
	"idle_dances": "Idle dances: stand still a while and everyone dances",
	"touch_controls": "On-screen touch controls (Auto: on a phone, or once you touch the screen)",
	"touch_size": "Touch controls size", "touch_alpha": "Touch controls opacity",
	"stick_pound": "Stick / key down in the air ground pounds (any controller)",
	"stick_jump": "Tap stick / key up to jump (any controller)",
	"double_tap_sprint": "Double tap a direction to sprint (any controller)",
	"wii_tilt": "Wii Remote: twist to turn the camera, tip to look up and down",
	"separate_keyboards": "Separate keyboards: each one is its own player",
	"cam_p1": "3D map camera: P1 steers it (mouse or right stick)", "cam_p2": "3D map camera: P2 steers it too",
	"cam_p3": "3D map camera: P3 steers it too", "cam_p4": "3D map camera: P4 steers it too",
	"auto_update": "Auto-update the PC download (it downloads while you play, installs when you close the game)",
	"coin_drop": "Coin drop: getting hit knocks coins out",
	"player_collision": "Player collision (stand on heads, bump)", "fullscreen": "Fullscreen (F11)",
	"allow_portrait": "Allow portrait (experimental): play with a phone held upright",
	"any_start": "Anyone can start levels (off: only P1)",
	"anti_grav": "AntiGrav: walk up steep hills and mountains as if they were flat ground (islands and 3D levels)",
	"experimental": "Experimental: Day and Night, Light and Dark (each level's two versions, players' circles and orbs, Light and Dark coins, the dark bubble)",
	"spin_kills": "Spin kills: one spin knocks out an enemy (off: a spin shoves it, 2-3 knock it out)",
	"enemies_follow": "Enemies follow: every walking enemy in a level hunts you down, as in Gladiator Waves",
	"infinite_lives": "Infinite lives: a knock-out never costs a life (everyone, bots too: back in a bubble every time)",
	"offscreen_ko": "Offscreen Kill Tick: off the screen too long (levels and minigames) starts a 10 s knock-out countdown (off: the magnifier only shows where you are)",
	"models": "3D models (all of them: Auto turns them off when it's slow)", "hats_3d": "3D hats on the islands (with 3D player models)",
	"art_style": "Everything else (levels, effects...): 3D where there's a 3D version (ink for the rest), ink or pixel",
	"quality": "Quality: every part at once (High 3D, Medium ink, Low pixel; Custom: set one by one below)",
	"players_style": "Players (on the islands and in 3D levels): 3D, ink or pixel",
	"hats_style": "Hats: 3D (on 3D players), ink or pixel", "pets_style": "Pets and mounts: 3D, ink or pixel",
	"enemies_style": "Enemies and bosses: 3D, ink or pixel", "items_style": "Items (coins, chests, pickups): 3D, ink or pixel", "hud_style": "HUD (player cards, pets in menus): 3D, ink or pixel",
	"performance": "Performance mode: far things lighter (3D close, ink further, pixel far out)",
	"shadows": "Shadows in 3D (the islands and 3D levels; next island)"}
## The same, short enough for the little menus.
const SHORT := {"volume": "Volume", "music": "Music", "sfx": "Sound", "ambience": "Ambience", "read_aloud": "Read aloud", "cam_zoom": "Zoom", "ui_size": "UI size", "render_scale": "3D res", "shake": "Shake", "chat_bubbles": "Chat bubbles", "bot_list": "Players list",
	"rumble": "Rumble", "lighting": "Lighting", "models": "3D models", "hats_3d": "3D hats", "art_style": "Everything else",
	"quality": "Quality", "players_style": "Players", "hats_style": "Hats", "pets_style": "Pets", "enemies_style": "Enemies", "items_style": "Items", "hud_style": "HUD",
	"performance": "Performance", "shadows": "Shadows", "lives": "Lives", "pvp": "PvP", "teams": "Teams", "team_stack": "Team Stack",
	"coin_drop": "Coin drop", "player_collision": "Collision", "touch_controls": "Touch", "touch_size": "Touch size", "touch_alpha": "Touch opacity", "idle_dances": "Dances", "stick_pound": "Stick pound", "stick_jump": "Stick jump", "double_tap_sprint": "Tap sprint", "wii_tilt": "Wii tilt look", "separate_keyboards": "Keyboards", "cam_p1": "Camera P1",
	"cam_p2": "Camera P2", "cam_p3": "Camera P3", "cam_p4": "Camera P4", "auto_update": "Auto-update", "fullscreen": "Fullscreen", "allow_portrait": "Portrait", "any_start": "Anyone starts", "spin_kills": "Spin kills", "enemies_follow": "Enemies follow", "offscreen_ko": "Offscreen Kill Tick", "infinite_lives": "Infinite lives", "anti_grav": "AntiGrav", "experimental": "Experimental"}
## Settings with named choices (left / right steps through them).
const CHOICES := {"models": ["auto", "3d", "pixel"], "art_style": ["3d", "ink", "pixel"],
	"quality": ["high", "medium", "low", "custom"], "players_style": ["3d", "ink", "pixel"], "hats_style": ["3d", "ink", "pixel"],
	"pets_style": ["3d", "ink", "pixel"], "enemies_style": ["3d", "ink", "pixel"], "items_style": ["3d", "ink", "pixel"],
	"hud_style": ["3d", "ink", "pixel"],
	"ui_size": ["ui_auto", "ui_100", "ui_115", "ui_130", "ui_145"],
	"render_scale": ["res_auto", "res_100", "res_85", "res_70", "res_50"],
	"touch_controls": ["auto", "on", "off"], "touch_size": ["t_80", "t_100", "t_120", "t_140"]}
const CHOICE_NAMES := {"auto": "Auto (3D, pixel if slow)", "3d": "3D", "pixel": "Pixel", "ink": "Ink",
	"high": "High (3D)", "medium": "Medium (ink)", "low": "Low (pixel)", "custom": "Custom (a mix)",
	"ui_auto": "Auto", "ui_100": "100%", "ui_115": "115%", "ui_130": "130%", "ui_145": "145%",
	"on": "On", "off": "Off", "t_80": "Small", "t_100": "Medium", "t_120": "Large", "t_140": "Huge",
	"res_auto": "Auto", "res_100": "100%", "res_85": "85%", "res_70": "70%", "res_50": "50%"}


static func value_text(key: String) -> String:
	var v: Variant = value_of(key)
	if v is bool:
		return "On" if v else "Off"
	if key == "touch_controls" and str(v) == "auto":
		return "Auto"
	if CHOICES.has(key):
		return CHOICE_NAMES.get(str(v), str(v))
	return "%d%%" % roundi(float(v) * 100.0)


## A row's value: a game rule as the room has it (online: the same on every machine), else this machine's setting.
static func value_of(key: String) -> Variant:
	if key == "cam_zoom":
		return Session.zoom_of(_who)
	return Session.rule(key) if Session.RULES.has(key) else Session.settings.get(key)


## Is row `index` (with `colour_slot`, as lines() counts) part of the game - a player's colour, hat or team,
## or a game rule - rather than this machine's own setting? Online every machine makes those changes.
static func game_row(index: int, colour_slot := -1) -> bool:
	if group == "settings":
		return colour_slot >= 0 and index < 2
	if index >= keys().size():
		return true  # (your team)
	return index >= 0 and Session.RULES.has(keys()[index])


## The rows a menu shows (then "Back"). A pause menu passes who paused as
## `colour_slot`: that player's colour comes first, cycled with left / right.
static func lines(colour_slot := -1, short := false) -> Array:
	_who = colour_slot
	var out: Array = []
	if colour_slot >= 0 and group == "settings":
		if short:
			out.append("Colour   < %s >" % Session.look_name(Session.color_index_of(colour_slot)))
			out.append("Hat   < %s >" % Hats.name_of(Session.hat_of(colour_slot)))
		else:
			out.append("Your colour (%s)   < %s >" % [Session.tag_of(colour_slot), Session.look_name(Session.color_index_of(colour_slot))])
			out.append("Your hat   < %s >" % Hats.name_of(Session.hat_of(colour_slot)))
	for k in keys():
		if short:
			var v: Variant = value_of(k)
			out.append("%s   < %s >" % [SHORT[k], str(CHOICE_NAMES.get(str(v), str(v))).get_slice(" (", 0) if CHOICES.has(k) else value_text(k)])
		else:
			out.append("%s   < %s >" % [label(k), value_text(k)])
	if colour_slot >= 0 and Session.teams_on() and group == "rules":
		out.append("Team   < %s >" % Session.team_name(Session.team_of(colour_slot)) if short
			else "Your team   < %s >" % Session.team_name(Session.team_of(colour_slot)))
	out.append("Back")
	return out


## How many rows before "Back".
static func count(colour_slot := -1) -> int:
	if colour_slot < 0:
		return keys().size()
	if group == "rules":
		return keys().size() + (1 if Session.teams_on() else 0)
	return keys().size() + 2


## dir: -1 / +1. Booleans flip; volumes step by 10%; the colour row (with a
## `colour_slot`) moves to the next colour nobody else has. Returns true when
## it changed a colour (the caller repaints that player).
static func change(index: int, dir: int, colour_slot := -1) -> bool:
	_who = colour_slot
	if colour_slot >= 0 and group == "settings":
		if index == 0:
			return Session.cycle_color(colour_slot, dir) >= 0
		if index == 1:
			Session.cycle_hat(colour_slot, dir)
			return true
		index -= 2
	if colour_slot >= 0 and group == "rules" and index == keys().size():
		Session.cycle_team(colour_slot, dir)
		return true
	if index < 0 or index >= keys().size():
		return false
	var k := keys()[index]
	var v: Variant = value_of(k)
	var nv: Variant
	if v is bool:
		nv = not v
	elif CHOICES.has(k):
		var options: Array = CHOICES[k]
		nv = options[wrapi(options.find(v) + dir, 0, options.size())]
	else:
		nv = clampf(snappedf(float(v) + 0.1 * dir, 0.1), StageCamera.ZOOM_LOW if k == "cam_zoom" else 0.0, 1.0)
	if Session.RULES.has(k):
		Net.set_rule(k, nv)  # (online: the room's rule, for everyone)
	elif k == "cam_zoom":
		Session.set_zoom(colour_slot, nv)  # (that player's own; the shared one too)
	else:
		Session.set_setting(k, nv)
	return false
