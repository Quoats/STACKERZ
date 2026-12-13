class_name Styles

## Each part of the game in its own art style (the Graphics page): its "<part>_style" setting picks 3D, Ink
## or Pixel. 3D is the part's 3D models (players' figures, the enemies' and bosses' models, the pets' and
## mounts', 3D hats, the HUD's pictures of them: IconStudio), with ink sprites for anything of it that has no
## model yet; 3D also needs the 3D models master switch ("models": Auto turns them off when it's slow,
## RigModel.wanted()), else it's Ink. Everything that isn't one of these parts (the levels, items, effects,
## props) follows the "art_style" setting (Art.ink_on()).

const PARTS: Array[String] = ["players", "hats", "pets", "enemies", "items", "hud"]
const NAMES := {"players": "Players", "hats": "Hats", "pets": "Pets & mounts", "enemies": "Enemies & bosses",
	"items": "Items (coins, chests, pickups)", "hud": "HUD"}
## The items' sheets (the Items part): coins, crowns, seeds, power-ups, hearts, checkpoints, flags, boxes.
const ITEM_SHEETS := ["coin", "coin_silver", "coin_bronze", "coin_red", "coin_blue", "coin_green", "coin_ghost",
	"medal", "medal_2", "medal_3", "medal_4", "checkpoint", "goal", "goal_red", "spring", "item_box", "heart", "gift"]
const CHOICES: Array[String] = ["3d", "ink", "pixel"]

static var _enemy_sheets := {}

## A 2D level's own art style while it's being played (World): every part set to 3D shows in it there - a
## side-on level is drawn flat, Ink unless the level says otherwise (its "style") or the levels are Pixel.
## A part the player set to Ink or Pixel keeps that. "" on the islands and inside 3D sections.
static var level_style := ""


## "3d", "ink" or "pixel" for `part` ("" or anything else: the global art style).
static func of(part: String) -> String:
	if not PARTS.has(part):  # (everything else: its own setting, 3D falling back to ink where there's no 3D)
		var a := str(Session.settings.get("art_style", "ink"))
		return a if CHOICES.has(a) else "ink"
	var v := str(Session.settings.get(part + "_style", "3d"))
	v = v if CHOICES.has(v) else "3d"
	if v == "3d" and level_style != "":
		return level_style
	return v


## Into a 2D level (its style), or out of one ("": into a 3D section, back to the islands): everything on
## screen restyles there and then, as when the Graphics page changes a part's style.
static func set_level_style(style: String) -> void:
	if style == level_style:
		return
	var was := {}
	for part in PARTS:
		was[part] = of(part)
	level_style = style
	for part in PARTS:  # (only what looks different now: nothing to redo for a part set to Ink anyway)
		if of(part) != was[part]:
			Session.setting_changed.emit(key(part))


## This part as 3D models now (its style is 3D and the models master switch lets it).
static func models(part: String) -> bool:
	return of(part) == "3d" and RigModel.wanted()


## This part's flat pictures in ink (Ink, or 3D's sprites), else pixel.
static func ink(part: String) -> bool:
	if not PARTS.has(part):
		return Art.ink_on()
	return of(part) != "pixel"


## Performance mode (Graphics): far things in a lighter style - 3D models only within PERF_NEAR of the
## nearest player, ink sprites out to PERF_FAR (from the camera), pixel ones past it (in 3D: the islands and 3D levels).
const MODEL_FAR := 18.0      # (off: a model this near a player, then its ink sprite)
const PERF_NEAR := 10.0

## Where the players are (WorldMap sets it every frame): a model's swap to its sprite goes by the nearest of them,
## not the camera, which hangs well back. Empty: by the camera after all.
static var swap_eyes := PackedVector3Array()


## How far `at` is from the nearest player, for the 2D <-> 3D swap (Styles.model_blend).
static func swap_distance(cam: Camera3D, at: Vector3) -> float:
	if swap_eyes.is_empty():
		return MapSplit.view_distance(cam, at) if cam != null else 0.0
	var d := INF
	for e in swap_eyes:
		d = minf(d, e.distance_to(at))
	return d
const PERF_FAR := 30.0


static func performance() -> bool:
	return bool(Session.settings.get("performance", false))


## A model's swap to its billboard is a quick dissolve over this last bit of the way (and back, coming near).
const FADE_BAND := 2.0
## The sprite is all in by this far through the swap, and the model only starts dissolving here: they overlap
## in the middle, so there's never a moment with neither (BossModel's shaders use the same split).
const SPRITE_IN := 0.4
const MODEL_FROM := 0.4


## How far a model at `dist` from the camera is through its swap to its billboard: 0 the model alone, 1 the sprite
## alone, between them both (the model dissolving away in the shader, the sprite fading in).
static func model_blend(dist: float) -> float:
	var far := model_far()
	if is_inf(far):
		return 0.0
	BossModel.set_fade_far(far)
	return clampf((dist - (far - FADE_BAND)) / FADE_BAND, 0.0, 1.0)


## A billboard's side of that swap: unseen with its model whole, fading in while the model dissolves, solid once
## it's alone. It fades by a fine dither (hashed alpha), not blending: a blended sprite shows the faint box of its
## see-through background, a hashed one keeps its cut-out edge while it thins, much like the model's dissolve.
static func fade_sprite(s: SpriteBase3D, k: float, base := 1.0) -> void:
	s.layers = 1 if k > 0.0 else 0
	var fading := k > 0.0 and k < 1.0
	if fading and not s.has_meta(&"cut"):
		s.set_meta(&"cut", s.alpha_cut)
		# (a browser's renderer has no hashed alpha: the see-through background came out a black box, so it blends)
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if OS.has_feature("web") else SpriteBase3D.ALPHA_CUT_HASH
	elif not fading and s.has_meta(&"cut"):
		s.alpha_cut = s.get_meta(&"cut")
		s.remove_meta(&"cut")
	s.transparency = 0.0
	s.modulate.a = base * (minf(k / SPRITE_IN, 1.0) if fading else 1.0)


## How far from the camera a 3D model is drawn (past it, its sprite).
static func model_far() -> float:
	if ShaderWarm.active:
		return INF  # (behind the loading screen, every model drawn once)
	return PERF_NEAR if performance() else MODEL_FAR


## A sprite this far away drawn in pixel (performance mode, far out)?
static func pixel_far(dist: float) -> bool:
	return performance() and dist > PERF_FAR


static func key(part: String) -> String:
	return part + "_style"


## Which part a sprite sheet belongs to ("" for none: the global art style).
static func part_of_sheet(sheet: String) -> String:
	if sheet.begins_with("sprout_v") or sheet.begins_with("mount_") or sheet.begins_with("pet_"):
		return "pets"
	if sheet in ITEM_SHEETS or sheet.begins_with("power_") or sheet.begins_with("seed_"):
		return "items"
	if _enemy_sheets.is_empty():
		_learn_enemies()
	if _enemy_sheets.has(sheet):
		return "enemies"
	for prefix: String in _enemy_sheets.get("__prefixes", []):
		if sheet.begins_with(prefix):
			return "enemies"
	return ""


## The enemies' and bosses' sheets: the Catalog's (Enemies, Hazards that move, Bosses) and each family's
## world skins (MapEnemies.SKINS: "walker_" + the theme's).
static func _learn_enemies() -> void:
	for t: String in Catalog.TYPES:
		var info: Dictionary = Catalog.TYPES[t]
		if (str(info.get("group", "")) in ["Enemies", "Bosses"] or MapEnemies.is_enemy(t)) and info.has("icon"):
			_enemy_sheets[str(info.icon)] = true  # (ember, crusher, bullet: enemies too, wherever they're listed)
	var prefixes: Array[String] = []
	for k: String in MapEnemies.SKINS:
		var skin: Array = MapEnemies.SKINS[k]
		if skin.size() > 1 and str(skin[1]) != "":
			prefixes.append(str(skin[1]))
		if skin.size() > 0 and str(skin[0]) != "":
			_enemy_sheets[str(skin[0])] = true
	for boss: String in ["blob_king", "frost_golem", "phantom_king", "skeleton_king", "sky_dragon", "el_toro", "captain",
			"pharaoh", "mothership", "king_chicken"]:
		_enemy_sheets[boss] = true
	_enemy_sheets["__prefixes"] = prefixes
