class_name Chest extends Entity

## A treasure chest (also on the world map: WorldMap, MapBuilder.chest). Open it by grabbing it (Grab while touching it), or by
## hitting it: a spin, a ground pound, a thrown friend or shell, a bump from
## below. What's inside goes by its tier (`tier`; "auto" rolls one from the
## level and the chest's spot, so every machine agrees):
##   wood     coins (its look is the world's own chest)
##   iron     a power-up from any world
##   gold     an extra life and a pile of coins
##   crystal  a hat or a trail to keep and wear (one you don't have yet; else 100 coins)
## Once opened, the whole chest pops away. Knock the ground out from under one
## (smash the brick it sits on) and it falls until it lands, still shut.
## The chests are from PixelChests (CC0, tools/import_vfx.py).

const SCALE := 2.5  # the 22 px chest art, in game pixels
const TIERS: Array[String] = ["wood", "iron", "gold", "crystal"]
const ODDS: Array[int] = [50, 80, 95, 100]  # "auto": cumulative chances out of 100
const POWERS: Array[String] = ["speed", "jump", "triple_jump", "wings", "lasso", "spurs", "cutlass", "parrot",
	"ankh", "sun_disc", "blaster", "moon_boots", "bubbles", "bow", "fire_flower", "hammer", "claws", "jetpack", "magnet", "twin", "star"]
const SKINS := {"meadow": "wood", "snow": "snow", "cave": "cave", "castle": "castle", "haunt": "haunt",
	"manor": "manor", "roost": "roost", "west": "west", "pirate": "pirate", "desert": "desert", "alien": "alien"}

var opened := false
var tier := "wood"
var _base: Sprite2D
var _lid: Sprite2D
var _lid_t := -1.0  # presentation: the lid flying off (seconds since it opened)
var _poofed := false
var ground_tilt_always := true  # (GroundTilt: a chest stands on the ground for good)


func setup() -> void:
	super()
	always_active = true
	size = Vector2(56, 50)
	tier = tier_of(str(prop("tier", "auto")), _roll(1))
	var tex := Vfx.chest_texture(skin_of(tier, theme()))
	var lid := int(Vfx.data().get("chest_lid", 9))
	_base = _part(tex, lid, 22 - lid)
	_lid = _part(tex, 0, lid)


## A chest's tier: `tier` itself, or for "auto" one rolled from `roll` (ODDS).
static func tier_of(tier: String, roll: int) -> String:
	if TIERS.has(tier):
		return tier
	var r := absi(roll) % 100
	for i in ODDS.size():
		if r < ODDS[i]:
			return TIERS[i]
	return TIERS[0]


## Which chest art a tier wears: a wooden one is the world's own.
static func skin_of(p_tier: String, p_theme: String) -> String:
	return p_tier if p_tier != "wood" else str(SKINS.get(p_theme, "wood"))


## A crystal chest's prize for `slot`: a hat or a trail they don't have yet
## (picked by `roll`), kept with the ones they own. {hat = index} or
## {trail = id}; {} when they have everything.
static func give_wearable(slot: int, roll: int) -> Dictionary:
	var have := Session.hats_for(slot)
	var o: Dictionary = Session.owned_of(slot).duplicate(true)
	var choices: Array[Dictionary] = []
	for i in Hats.count():
		if not have.has(i) and not Hats.found_only(i):  # (crowns are found, not won)
			choices.append({hat = i})
	for t: String in MapMenus.TRAILS:
		if not Session.owns_trail(slot, t) and Achievements.gives("trail", t).is_empty():  # (not the ones to earn)
			choices.append({trail = t})
	for c: String in Costumes.ids():
		if not Session.owns_costume(slot, c) and Achievements.gives("costume", c).is_empty():
			choices.append({costume = c})
	if choices.is_empty():
		return {}
	var got := choices[absi(roll) % choices.size()]
	if got.has("hat"):
		(o.hats as Array).append(Hats.id_of(int(got.hat)))
	elif got.has("costume"):
		var owned_costumes: Array = o.get("costumes", [])
		owned_costumes.append(got.costume)
		o.costumes = owned_costumes
	else:
		(o.trails as Array).append(got.trail)
	Session.set_owned(slot, o)
	return got


## What give_wearable() gave, by name, and its picture.
static func wearable_name(got: Dictionary) -> String:
	if got.has("costume"):
		return Costumes.name_of(str(got.costume))
	return Hats.name_of(int(got.hat)) if got.has("hat") else str(MapMenus.TRAILS[got.trail][0])


static func wearable_icon(got: Dictionary) -> Texture2D:
	if got.has("costume"):
		return Costumes.icon(str(got.costume))
	return Hats.texture(int(got.hat)) if got.has("hat") else Trail.icon(str(got.trail))


## A part of the chest art (rows `from`, `rows` tall), bottom-centred on the chest.
func _part(tex: AtlasTexture, from: int, rows: int) -> Sprite2D:
	var s := Sprite2D.new()
	if tex == null:
		return s
	var k := float(Vfx.chest_k())
	var at := AtlasTexture.new()
	at.atlas = tex.atlas
	at.region = Rect2(tex.region.position + Vector2(0, from * k), Vector2(22, rows) * k)
	s.texture = at
	s.centered = false
	s.scale = Vector2.ONE * SCALE / k
	s.position = Vector2(-11, from - 22) * SCALE
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if k > 1.0 else CanvasItem.TEXTURE_FILTER_NEAREST
	tilt_holder().add_child(s)  # (sits on and leans with a slope)
	return s


## A number from this level and this chest's spot (the same on every machine, every time).
func _roll(salt: int) -> int:
	var key := world.level_key if world != null else ""
	return absi(hash([key, Vector2i((position / TILE).floor()), salt]))


func hit_rect() -> Rect2:
	return Rect2() if opened else super()


func touch(p: Player) -> void:
	if not opened and not p.dead and p.input.just(InputFrame.GRAB):
		_open(p)


## GRAB near a chest opens it even pressed a few ticks early or a little off to the side
## (touch() alone needs the press on the very tick the boxes overlap).
const GRAB_REACH := 18.0
const GRAB_BUFFER := 8  # ticks a GRAB press keeps counting
var _grab_buf: Dictionary = {}  # slot -> ticks left


func _check_grabs() -> void:
	var reach := hit_rect().grow(GRAB_REACH)
	for p in world.players:
		if p.dead:
			continue
		var left := int(_grab_buf.get(p.slot, 0))
		if p.input.just(InputFrame.GRAB):
			left = GRAB_BUFFER
		if left > 0 and reach.intersects(p.body_rect()):
			_grab_buf.clear()
			_open(p)
			return
		_grab_buf[p.slot] = maxi(left - 1, 0)


func hit(how: String, from_x: float) -> void:
	if opened or how == "":
		return
	var best: Player = null
	for p in world.players:
		if not p.dead and (best == null or absf(p.position.x - from_x) < absf(best.position.x - from_x)):
			best = p
	if best != null:
		_open(best)


func _open(p: Player) -> void:
	opened = true
	_lid_t = 0.0
	for c in get_children():
		if c is AnimatedSprite2D:
			c.queue_free()  # (its twinkle: nothing left to find)
	var top := position + Vector2(0, -40)
	Sfx.play(&"secret", position)
	Vfx.event(&"chest", top)
	var who := Session.look_color(p.color)
	match tier:
		"wood":
			var n := 10 + _roll(2) % 11
			world.add_coins(n, top, p)
			world.float_text("+%d" % n, top + Vector2(0, -20), Color.GOLD)
		"iron":
			var kind := POWERS[_roll(3) % POWERS.size()]
			p.give(kind)
			world.powered_up(p, kind, top)
		"gold":
			world.one_up(p, top + Vector2(0, -20))
			world.add_coins(25, top, p)
			Vfx.spawn("firework_b", top + Vector2(0, -60))
		"crystal":
			Vfx.spawn("firework_a", top + Vector2(-40, -70))
			Vfx.spawn("firework_b", top + Vector2(40, -90))
			var got := give_wearable(p.slot, _roll(4))
			if got.is_empty():
				Session.add_coins(p.slot, 100)
				world.hud.flash("%s opened a crystal chest: 100 coins!" % Session.tag_of(p.slot), 2.2, Art.icon("coin"), who)
			else:
				world.hud.flash("%s opened a crystal chest: the %s!" % [Session.tag_of(p.slot), wearable_name(got)], 2.6,
					wearable_icon(got), who)
	var more := PetGrowth.chest_more(p)
	if more > 0:  # (a Treasure Hunter's nose for the last few)
		world.add_coins(more, top, p)
		world.float_text("+%d" % more, top + Vector2(0, -52), PetGrowth.POWER_COLOURS.chest)
	Achievements.add("chests")
	if p.is_a_bot():
		Achievements.add("bot_chests")


## Nothing under it (its brick smashed): it falls, and lands on the next ground.
func tick(dt: float) -> void:
	if not opened:
		_check_grabs()
	if opened or world.level.can_stand_at(position + Vector2(0, 4)):
		velocity.y = 0.0
		return
	velocity.y = minf(velocity.y + Tuning.GRAVITY * dt, Tuning.MAX_FALL)
	var next := position + Vector2(0, velocity.y * dt)
	if world.level.can_stand_at(next + Vector2(0, 1)):  # landed: on top of that cell
		next.y = floorf((next.y + 1.0) / Level.TILE) * Level.TILE
		velocity.y = 0.0
		Sfx.play(&"thud", next, 1.2)
		world.effect("poof", next)
	position = next
	if position.y > world.level.bounds.end.y + 100.0:
		alive = false


func _process(delta: float) -> void:
	if _lid_t < 0.0 or _lid == null:
		return
	# presentation: the lid pops up, tips back and fades, then the whole chest pops away
	_lid_t += delta
	var k := clampf(_lid_t / 0.6, 0.0, 1.0)
	_lid.position = Vector2(-11.0, -22.0) * SCALE + Vector2(10.0 * k, -46.0 * DetMath.sin(k * PI * 0.5) + 30.0 * k * k)
	_lid.rotation = 0.9 * k
	_lid.modulate.a = 1.0 - k * k
	var gone := clampf((_lid_t - 0.5) / 0.35, 0.0, 1.0)  # the base: shrinks into a puff
	if _base != null:
		_base.modulate.a = 1.0 - gone
		_base.scale = Vector2.ONE * SCALE / float(Vfx.chest_k()) * (1.0 - 0.4 * gone)
		_base.position = Vector2(-11, (int(Vfx.data().get("chest_lid", 9)) - 22)) * SCALE * (1.0 - 0.4 * gone)
	if gone > 0.0 and not _poofed:
		_poofed = true
		Vfx.spawn("poof", position + Vector2(0, -24))
	if k >= 1.0 and gone >= 1.0:
		_lid.visible = false
		if _base != null:
			_base.visible = false
		_lid_t = -1.0


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(int(opened))
