class_name PetGrowth extends RefCounted

## Pets grow up with you. The pets following you earn XP from what everyone playing does together (coins, enemies,
## chests, levels, bosses, kindness: everything comes through Achievements.add, on the same tick on every machine).
## One of them is your buddy: it earns all of it, the rest of the line a quarter each. A treat (from chests, secrets,
## bosses, the day's challenges and team goals - never sold) is a lump of XP for the pet you pick.
##   levels 1-50, in five stages: Baby, Kid (10: a bit bigger, its first trick), Grown (20: its second), Golden (35),
##   Rainbow (50). A pet at level 1 is the size it always was; growing only ever adds.
##   the buddy's perk, a little stronger each stage: a flying pet pulls in coins near you, a sea pet swims you along
##   faster, any other sniffs out secrets. Off wherever players are up against each other or the clock (fair()).
##   a golden or rainbow buddy lends you a second perk too: that of the next pet in your line with another one.
##   Gold and rainbow only ever come from growing up: no pet starts out that way (Followers.HIDDEN: the eight that did).
##   crouch still by your pets and the nearest gets a cuddle (Followers._cuddling): only shown, worth nothing.
## Nothing goes hungry, nothing is lost by staying away, and nothing here can be bought.
## Kept in Session.owned[slot]: "pet_xp" {pet: XP in quarters}, "buddy" (a pet), "treats" (how many).

const MAX_LEVEL := 50
const STAGE_FROM: Array[int] = [1, 10, 20, 35, 50]
const STAGE_NAMES: Array[String] = ["Baby", "Kid", "Grown", "Golden", "Rainbow"]
const STAGE_SIZE: Array[float] = [1.0, 1.08, 1.16, 1.2, 1.25]
enum Stage { BABY, KID, GROWN, GOLDEN, RAINBOW }
const QUARTERS := 4         # XP is kept in quarters, so a quarter share is a whole number
const NEED := 40            # a level takes this much XP...
const NEED_EACH := 12       # ...and this much more for every level it already is
const TREAT_XP := 120
const AGAIN_XP := 80        # freeing a pet you already have: a lump of XP for it
const TREATS_MAX := 999

## What a thing counted is worth in XP (each time)...
const WORTH := {"coins": 1, "stomps": 3, "powerups": 3, "seeds": 15, "chests": 20, "secrets": 25, "sprouts": 25,
	"golden_sprouts": 60, "clears": 60, "stack_clears": 20, "remix_clears": 20, "bosses": 150, "kindness": 10, "catches": 5,
	"fireball_kos": 2, "party_games": 40, "runaways": 40, "daily": 40, "team_goals": 80}
## ...and in treats.
const TREATS := {"chests": 1, "secrets": 1, "bosses": 3, "daily": 1, "team_goals": 3, "runaways": 2,
	"golden_sprouts": 5}  # (a world's hidden pet: found with a bag of them)

## The perks' sizes, by how far the buddy's grown (rank 1 to 5).
const PULL_REACH := 90.0        # px: coins this close come to you (the Coin Magnet: 260)...
const PULL_REACH_EACH := 20.0   # ...and this much further a rank
const PULL_SPEED := 520.0
const SWIM_EACH := 0.06         # this much faster in water a rank
const SNIFF := 460.0            # px: how far off a buddy smells a secret...
const SNIFF_EACH := 90.0

static var _need_to: PackedInt32Array = []  # level - 1 -> the XP (in quarters) it takes to get there
static var _grew: Array = []                # [slot, pet, its new level]: to show (say)
static var _dirty := false                  # XP not written yet
static var _since := 0.0                    # ...for this long


# --- levels --------------------------------------------------------------------

static func _table() -> PackedInt32Array:
	if _need_to.is_empty():
		var t: PackedInt32Array = [0]
		for l in range(1, MAX_LEVEL):
			t.append(t[l - 1] + (NEED + NEED_EACH * l) * QUARTERS)
		_need_to = t
	return _need_to


static func level_at(quarters: int) -> int:
	var t := _table()
	var l := 1
	while l < MAX_LEVEL and quarters >= t[l]:
		l += 1
	return l


static func quarters_of(slot: int, v: int) -> int:
	return _quarters(Session.owned_of(slot), v)


static func _quarters(o: Dictionary, v: int) -> int:
	var x: Variant = o.get("pet_xp", {})
	return int((x as Dictionary).get(v, 0)) if x is Dictionary else 0


static func level_of(slot: int, v: int) -> int:
	return level_at(quarters_of(slot, v))


static func stage_at(level: int) -> int:
	var s := 0
	for i in STAGE_FROM.size():
		if level >= STAGE_FROM[i]:
			s = i
	return s


static func stage_of(slot: int, v: int) -> int:
	return stage_at(level_of(slot, v))


## [XP into its level, XP the level takes] (the last level: full).
static func progress(slot: int, v: int) -> Vector2i:
	var q := quarters_of(slot, v)
	var l := level_at(q)
	if l >= MAX_LEVEL:
		return Vector2i(1, 1)
	var t := _table()
	return Vector2i((q - t[l - 1]) / QUARTERS, (t[l] - t[l - 1]) / QUARTERS)


# --- the buddy -----------------------------------------------------------------

## The pet `slot` picked, while it's following them; else the first of their line (-1: nobody following).
static func buddy_of(slot: int) -> int:
	return _buddy(Session.owned_of(slot))


static func _buddy(o: Dictionary) -> int:
	var line: Array = o.get("pets_on", [])
	if line.is_empty():
		return -1
	var b := int(o.get("buddy", -1))
	return b if line.has(b) else int(line[0])


static func set_buddy(slot: int, v: int) -> void:
	var o: Dictionary = Session.owned_of(slot).duplicate(true)
	o.buddy = v
	Session.set_owned(slot, o)


# --- earning -------------------------------------------------------------------

## Something was counted (Achievements.add): everyone playing's pets learn from it.
static func count(stat: String, n: int) -> void:
	if n <= 0 or not (WORTH.has(stat) or TREATS.has(stat)):
		return
	var xp := int(WORTH.get(stat, 0)) * n
	var treats := int(TREATS.get(stat, 0)) * n
	for e in Session.roster:
		if not BotBrain.is_bot(int(e.get("device", 0))):
			_earn(int(e.slot), xp, treats)
	for o: Dictionary in _own_players():  # (an online guest's own pets, on its own save, learn as well)
		_earn_into(o, xp, treats, -1)
	_dirty = true


static func _earn(slot: int, xp: int, treats: int) -> void:
	if not Session.owned.has(slot):
		Session.owned[slot] = Session.owned_of(slot)
	_earn_into(Session.owned[slot], xp, treats, slot)


static func _earn_into(o: Dictionary, xp: int, treats: int, slot: int) -> void:
	if treats > 0:
		o.treats = mini(int(o.get("treats", 0)) + treats, TREATS_MAX)
	if xp <= 0:
		return
	var buddy := _buddy(o)
	for v: Variant in o.get("pets_on", []):
		_add(o, int(v), xp * QUARTERS if int(v) == buddy else xp, slot)


## `quarters` more XP for pet `v` in the collection `o` (`slot`'s, whose growing is shown; -1: not shown).
static func _add(o: Dictionary, v: int, quarters: int, slot: int) -> void:
	if not o.get("pet_xp") is Dictionary:
		o.pet_xp = {}
	var had := int((o.pet_xp as Dictionary).get(v, 0))
	var now := mini(had + quarters, _table()[MAX_LEVEL - 1])
	if now == had:
		return
	o.pet_xp[v] = now
	var l := level_at(now)
	if slot >= 0 and l > level_at(had):
		_grew.append([slot, v, l])
		Achievements.reach("pet_level", l)


## The collections on a guest's own save of the players on this machine ([] unless playing someone else's game).
static func _own_players() -> Array:
	var out: Array = []
	if not Session._own_economy is Dictionary:
		return out
	var mine: Dictionary = Session._own_economy.owned
	var n := 0
	for e in Session.roster:
		if int(e.get("peer", 1)) != Net.my_peer() or BotBrain.is_bot(int(e.get("device", 0))):
			continue
		if not mine.has(n):
			mine[n] = {"hats": [], "trails": [], "trail": ""}
		out.append(mine[n])
		n += 1
	return out


## A pet they already had, freed again: it learns from it instead.
static func again(slot: int, v: int) -> void:
	if slot < 0 or not Session.pets_of(slot).has(v):
		return
	if not Session.owned.has(slot):
		Session.owned[slot] = Session.owned_of(slot)
	_add(Session.owned[slot], v, AGAIN_XP * QUARTERS, slot)
	_dirty = true


static func treats_of(slot: int) -> int:
	return int(Session.owned_of(slot).get("treats", 0))


## Feeds pet `v` one treat. False: none left, or it's all grown up.
static func feed(slot: int, v: int) -> bool:
	if treats_of(slot) <= 0 or not Session.pets_of(slot).has(v) or level_of(slot, v) >= MAX_LEVEL:
		return false
	var o: Dictionary = Session.owned_of(slot).duplicate(true)
	o.treats = int(o.treats) - 1
	_add(o, v, TREAT_XP * QUARTERS, slot)
	Session.set_owned(slot, o)
	return true


# --- the buddy's perk ----------------------------------------------------------

## "pull", "swim" or "sniff": what a pet of this kind does as a buddy.
static func perk_kind(v: int) -> String:
	var kind: String = str(PropModels.PETS[v][2]) if v >= 0 and v < PropModels.PETS.size() else ""
	if kind in MapFollowers.FLY_KINDS:
		return "pull"
	return "swim" if kind in MapFollowers.SEA_KINDS else "sniff"


static func perk_words(v: int) -> String:
	return {"pull": "pulls in coins near you", "swim": "helps you swim faster", "sniff": "sniffs out secrets"}[perk_kind(v)]


## Do perks count here? Not where players are up against each other or the clock.
static func fair(in_game: bool) -> bool:
	return not in_game and not Session.race and not Session.speedrun and not bool(Session.rule("pvp"))


## A player's perk (Player or MapPlayer), as it is now: asked as they start and when they change pets, so a level
## gained half way through counts from the next place they go.
static func give_perk(p: Node, slot: int, in_game: bool) -> void:
	var b := buddy_of(slot) if fair(in_game) else -1
	var ranks := {"": 0, "pull": 0, "swim": 0, "sniff": 0}
	p.set(&"pet_perk", perk_kind(b) if b >= 0 else "")
	if b >= 0:
		ranks[perk_kind(b)] = stage_of(slot, b) + 1
		var two := helper_of(slot)
		if two >= 0:
			ranks[perk_kind(two)] = stage_of(slot, two) + 1
	p.set(&"pet_pull", ranks.pull)
	p.set(&"pet_swim", ranks.swim)
	p.set(&"pet_sniff", ranks.sniff)


## The pet whose perk a golden or rainbow buddy lends as well: the next in the line with another kind (-1: none).
static func helper_of(slot: int) -> int:
	var b := buddy_of(slot)
	if b < 0 or stage_of(slot, b) < Stage.GOLDEN:
		return -1
	for v: Variant in Session.owned_of(slot).get("pets_on", []):
		if perk_kind(int(v)) != perk_kind(b):
			return int(v)
	return -1


## [pets met, golden ones, rainbow ones] in `slot`'s collection (the Pets tab).
static func tally(slot: int) -> Vector3i:
	var n := Vector3i.ZERO
	for v in Followers.VARIANTS:
		if Session.pets_of(slot).has(v):
			var s := stage_of(slot, v)
			n += Vector3i(1, int(s == Stage.GOLDEN), int(s == Stage.RAINBOW))
	return n


static func pull_reach(rank: int) -> float:
	return PULL_REACH + PULL_REACH_EACH * rank


static func swim_mult(rank: int) -> float:
	return 1.0 + SWIM_EACH * rank


static func sniff_reach(rank: int) -> float:
	return SNIFF + SNIFF_EACH * rank


# --- showing it ----------------------------------------------------------------

## The growing since last time, up on this HUD and on the pet itself (World and WorldMap, each tick). A new stage is
## a card of its own; a plain level is only words for the buddy, or one at the front of a crowd is all you'd read.
static func say(hud: Hud, line: Node) -> void:
	if _grew.is_empty():
		return
	for g: Array in _grew:
		var slot: int = g[0]
		var v: int = g[1]
		var l: int = g[2]
		var new_stage := STAGE_FROM.has(l) and l > 1
		if line != null and is_instance_valid(line):
			line.call(&"grew", slot, v, new_stage)
		if new_stage:
			Achievements.announce("%s GREW UP!" % Followers.NAMES[v].to_upper(), "%s  -  level %d" % [STAGE_NAMES[stage_at(l)], l],
				_stage_words(stage_at(l)), "sprout_v%d" % v)
		elif hud != null and v == buddy_of(slot):
			hud.flash("%s's %s is level %d!" % [Session.tag_of(slot), Followers.NAMES[v], l], 1.8, Hud.pet_icon(v), Session.color_of(slot))
	_grew.clear()


static func _stage_words(stage: int) -> String:
	return ["", "Bigger, and it learned a trick", "All grown, with a second trick", "Its coat turned to gold: it lends you a second perk",
		"All the colours of the rainbow"][stage]


## Nothing left to show from before (a round starts).
static func round_starts() -> void:
	_grew.clear()


# --- saving --------------------------------------------------------------------

## Written every so often while playing (Achievements._process), and wherever the economy is.
static func tick_save(delta: float) -> void:
	if Session.economy_due:
		_coins_since += delta
		if _coins_since >= 2.0:
			_coins_since = 0.0
			Session.save_economy()
	if not _dirty:
		return
	_since += delta
	if _since >= 10.0:
		flush()


static var _coins_since := 0.0


static func flush() -> void:
	_since = 0.0
	if Session.economy_due:
		Session.save_economy()
	if not _dirty:
		return
	_dirty = false
	if Session._own_economy is Dictionary:
		Session._save_own("economy", "owned", Session._own_economy.owned)
	else:
		Session.save_economy()


## A collection from another machine (Session.clean_owned): plain numbers, in range.
static func clean(o: Dictionary) -> void:
	var out := {}
	if o.get("pet_xp") is Dictionary:
		for k: Variant in o.pet_xp:
			var x: Variant = o.pet_xp[k]
			if (k is int or k is float) and (x is int or x is float) and int(k) >= 0 and int(k) < Followers.VARIANTS:
				out[int(k)] = clampi(int(x), 0, _table()[MAX_LEVEL - 1])
	if out.is_empty():
		o.erase("pet_xp")
	else:
		o.pet_xp = out
	for k: String in ["buddy", "treats"]:
		if o.has(k):
			if o[k] is int or o[k] is float:
				o[k] = clampi(int(o[k]), -1 if k == "buddy" else 0, Followers.VARIANTS - 1 if k == "buddy" else TREATS_MAX)
			else:
				o.erase(k)


## A guest's lobby changes to a collection (Net._economy_request): the growing stays as this save has it, but for the
## treats they fed there, one treat's worth of XP each.
static func keep_grown(was: Dictionary, now: Dictionary) -> void:
	var fed := maxi(int(was.get("treats", 0)) - int(now.get("treats", 0)), 0)
	var got: Dictionary = now.get("pet_xp", {})
	now.pet_xp = (was.get("pet_xp", {}) as Dictionary).duplicate() if was.get("pet_xp") is Dictionary else {}
	for v: int in got:
		while fed > 0 and int(got[v]) > int(now.pet_xp.get(v, 0)):
			now.pet_xp[v] = mini(int(now.pet_xp.get(v, 0)) + TREAT_XP * QUARTERS, _table()[MAX_LEVEL - 1])
			fed -= 1
	now.treats = mini(int(was.get("treats", 0)), int(now.get("treats", 0)))


# --- how it looks --------------------------------------------------------------

## A 2D pet's coat, golden or rainbow (null: its own). Only its body turns: its flowers, scarf, horns and cheeks keep
## their own colours (brighter for it), so a golden Daisy is still Daisy. Smooth: its own light and dark kept, so its face
## and lines read. (`body`: its body's colour; the parts of the picture near that colour, in light or in shade, are body.)
const COAT := """
shader_type canvas_item;
uniform float rainbow = 0.0;
uniform vec3 body = vec3(-1.0);
varying vec2 at;
void vertex() { at = VERTEX; }
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
void fragment() {
	vec4 c = COLOR;
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float is_body = body.r < 0.0 ? 1.0 : 1.0 - smoothstep(0.17, 0.27, distance(normalize(c.rgb + 0.02), normalize(body + 0.02)));
	vec3 gold = mix(mix(vec3(0.42, 0.2, 0.03), vec3(1.0, 0.72, 0.12), smoothstep(0.08, 0.6, l)), vec3(1.0, 0.95, 0.62), smoothstep(0.62, 1.0, l));
	vec3 bow = mix(vec3(0.98), hue(at.x * 0.012 + at.y * 0.018 - TIME * 0.2), 0.62) * (0.3 + 0.82 * l);
	float shine = smoothstep(0.9, 1.0, sin((at.x + at.y) * 0.05 - TIME * 2.4)) * 0.34;
	vec3 coat = mix(gold, bow, rainbow);
	vec3 own = clamp(mix(vec3(l), c.rgb, 1.25) * 1.06, 0.0, 1.0);
	c.rgb = mix(c.rgb, mix(own, coat, is_body * mix(0.92, 0.86, rainbow)) + shine, smoothstep(0.05, 0.2, l));
	COLOR = c;
}
"""
static var _coats := {}  # Vector2i(golden 0 / rainbow 1, pet) -> its material
static var _coat_shader: Shader


## Pet `v`'s coat at `stage` (-1: any picture, all of it).
static func coat(stage: int, v := -1) -> ShaderMaterial:
	if stage < Stage.GOLDEN:
		return null
	var key := Vector2i(1 if stage >= Stage.RAINBOW else 0, v)
	if not _coats.has(key):
		if _coat_shader == null:
			_coat_shader = Shader.new()
			_coat_shader.code = COAT
		var m := ShaderMaterial.new()
		m.shader = _coat_shader
		m.set_shader_parameter(&"rainbow", float(key.x))
		if v >= 0 and v < PropModels.PETS.size():
			var b := Color(str(PropModels.PETS[v][0]))
			m.set_shader_parameter(&"body", Vector3(b.r, b.g, b.b))
		_coats[key] = m
	return _coats[key]


## Is a part this colour a 3D pet's body (BossModel.set_coat: what its coat covers)? As the 2D coat tells: near its
## body's colour, in light or in shade. Not its face, its cheeks or the things it wears.
static func coated(c: Color, type: String) -> bool:
	var v := type.trim_prefix("pet_").to_int()
	if v < 0 or v >= PropModels.PETS.size() or c.get_luminance() <= 0.12:
		return false
	var b := Color(str(PropModels.PETS[v][0]))
	var cheek := Color(str(PropModels.PETS[v][1]))
	var p := Vector3(c.r + 0.02, c.g + 0.02, c.b + 0.02).normalized()
	return not c.is_equal_approx(cheek) and p.distance_to(Vector3(b.r + 0.02, b.g + 0.02, b.b + 0.02).normalized()) < 0.2


## A thing a grown-up pet wears: its own colour, a little livelier beside all that gold.
static func livelier(c: Color) -> Color:
	return Color.from_hsv(c.h, minf(c.s * 1.2, 1.0), minf(c.v * 1.08, 1.0), c.a)


## A colour in gold, as light or as dark as it was.
static func gold(c: Color) -> Color:
	return Color("#8a5414").lerp(Color("#ffd75a"), clampf(c.get_luminance() * 1.25, 0.0, 1.0))


## The colours its sparkles come in (Followers.glitter): null for a pet that hasn't any.
static func rainbow_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	g.colors = PackedColorArray([Color("#ff6a7a"), Color("#ffb04a"), Color("#fff06a"), Color("#6ae88a"), Color("#6ab8ff"), Color("#c88aff")])
	return g


## Each stage's own colour: the Pets tab's words, bar and boxes.
const STAGE_COLOURS: Array[Color] = [Color("#9ad8ff"), Color("#8ae88a"), Color("#c8a0ff"), Color("#ffd23a"), Color("#ff8ad0")]


## The colours of a pet's paper bits: its body's and its cheeks', with gold in once it's golden and every colour as a rainbow.
static func colours(v: int, stage: int) -> PackedColorArray:
	if stage >= Stage.RAINBOW:
		return rainbow_ramp().colors
	var row: Array = PropModels.PETS[clampi(v, 0, PropModels.PETS.size() - 1)]
	var out: PackedColorArray = [Color(str(row[0])), Color(str(row[1])), Color.WHITE]
	if stage >= Stage.GOLDEN:
		out.append_array([Color("#ffd23a"), Color("#ffb02a")])
	return out


## One of `list` each, no blends between (a particle's first colour).
static func steps_of(list: PackedColorArray) -> Gradient:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var at: PackedFloat32Array = []
	for i in list.size():
		at.append(float(i) / list.size())
	g.offsets = at
	g.colors = list
	return g


static func fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	return g


## The next stage and how many levels off it is: "Golden in 6 levels" ("" for one all grown up).
static func next_words(level: int) -> String:
	var s := stage_at(level)
	if s >= Stage.RAINBOW:
		return ""
	var left := STAGE_FROM[s + 1] - level
	return "%s in %d level%s" % [STAGE_NAMES[s + 1], left, "" if left == 1 else "s"]


## A trick, `u` (0-1) of the way through: [how high (0-1), how far round it's spun, how far it's tumbled] in radians.
## Kids twirl; grown pets somersault as well.
static func trick(which: int, u: float) -> Vector3:
	var ease_u := u * u * (3.0 - 2.0 * u)
	var up := 4.0 * u * (1.0 - u)
	return Vector3(up, TAU * 2.0 * ease_u, 0.0) if which == 0 else Vector3(up * 1.5, 0.0, TAU * ease_u)


const TRICK_TIME := 0.8
const CUDDLE_AFTER := 0.7   # seconds crouched still by a pet before it's cuddled...
const CUDDLE_EACH := 0.9    # ...and between one heart and the next


## Tricks while its leader stands about: the next one's this long off (s), different for each pet.
static func trick_wait(v: int, n: int) -> float:
	return 5.0 + float(absi(hash(Vector2i(v, n))) % 60) * 0.1
