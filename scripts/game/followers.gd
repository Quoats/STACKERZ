class_name Followers extends Node2D

## Rescued sprouts trail behind the player who saved them in a little conga
## line, retracing their steps (jumps included), and cheer at the goal. Every
## kind you free joins your collection (Session.pets_of); the ones following
## you (Session.parade, up to MAX_PER_PLAYER, picked in the inventory's Pets
## tab) come along to every level and the map, and are saved.
## Presentation only: nothing here feeds back into the simulation, so they
## never touch online sync.

const VARIANTS := 99
## Cages only ever hold the first CAGE_VARIANTS; the next SHOP_PETS are sold in the map's shop; the
## last GOLDEN are the golden sprouts, one hidden in each world (never in a cage or the shop).
const CAGE_VARIANTS := 58
const SHOP_PETS := 20
const GOLDEN_FROM := CAGE_VARIANTS + SHOP_PETS
const GOLDEN := 8
const GOLDEN_SCALE := 1.25  # a golden sprout is a little bigger than the rest
## Pets everyone has from the start, free (Session.pets_of always includes them): Tiel the cockatiel.
## Numbered after the golden ones - a save keeps pets by number, so new ones go on the end.
const STARTERS: Array[int] = [GOLDEN_FROM + GOLDEN]
## Every sprout's name (tools/make_sprites.py SPROUTS draws them, in this order).
const NAMES: Array[String] = ["Sprout", "Daisy", "Leafy", "Shroomy", "Acorn", "Bowie", "Prince", "Beanie",
	"Starlet", "Berry", "Seedling", "Gem", "Uni", "Wizzy", "Bucky", "Snailey", "Plume", "Blossom",
	"Kitty", "Bunbun", "Ribbit", "Draco", "Boo", "Bolt", "Zorbie", "Waddle", "Buzz", "Inky",
	"Rex", "Foxy", "Hoot", "Gloop", "Jack", "Prickles", "Frosty", "Jelly", "Twinkle", "Digger",
	"Nibbles", "Biscuit", "Bamboo", "Gumtree", "Truffle", "Woolly", "Cheeky", "Leo", "Bruno", "Peep",
	"Squeak", "Bandit", "Shelly", "Spike", "Bambi", "Puddle", "Fang", "Splash", "Pebbles", "Pinch",
	"Blaze", "Tusk", "Lotl", "Capy", "Rusty", "Llamo", "Flossie", "Regal", "Moby", "Octo",
	"Chomp", "Stripes", "Zigzag", "Trunky", "Polly", "Snooze", "Gryff", "Kitsu", "Midas", "Prism",
	"Goldbloom", "Goldfrost", "Goldpumpkin", "Golddrake", "Goldtex", "Goldpearl", "Goldsand", "Goldzorb",
	"Tiel",
	# the bosses' pets (Session.BOSS_PETS)
	"Clucky", "Gloopy", "Frostbite", "Wisp", "Rattles", "Ember", "Toro", "Patches", "Sphinxy", "Zorbo",
	# the secret pets (CODE_PETS)
	"LazyLlama", "AnnaBanana"]
## The bosses' own pets: beat a boss and everyone playing gets its pet (Session.BOSS_PETS: which is whose).
const BOSS_FROM := 87
const BOSS_PET_COUNT := 10
## The secret pets: say one's name in chat, like a code, and everyone playing gets it (Net.pet_code).
const CODE_PETS: Array[int] = [97, 98]


static func code_pet(v: int) -> bool:
	return CODE_PETS.has(v)


## The secret pet whose name `text` is (any case, spaces or marks: "Lazy Llama!"), or -1.
static func pet_of_code(text: String) -> int:
	var said := ""
	for ch in text.to_lower():
		if ch >= "a" and ch <= "z":
			said += ch
		elif ch >= "0" and ch <= "9":
			return -1
	for v in CODE_PETS:
		if said == NAMES[v].to_lower():
			return v
	return -1


## How to meet a pet you haven't yet (the inventory's words).
static func how_to_meet(v: int) -> String:
	if code_pet(v):
		return "A secret pet: say its name in chat"
	if boss_pet(v):
		return "A boss's own pet: beat its boss to meet it"
	return "A golden sprout: it's hidden somewhere in its world" if golden(v) else "Free this one from a cage to meet it"


static func boss_pet(v: int) -> bool:
	return v >= BOSS_FROM and v < BOSS_FROM + BOSS_PET_COUNT


static func shop_only(v: int) -> bool:
	return v >= CAGE_VARIANTS and v < GOLDEN_FROM


static func starter(v: int) -> bool:
	return STARTERS.has(v)


## Every pet the shop sells, in order.
static func shop_pets() -> Array[int]:
	var out: Array[int] = []
	for v in VARIANTS:
		if shop_only(v):
			out.append(v)
	return out


## A golden sprout's trail: a few tiny gold sparkles drifting off behind it (left in the world, so
## they trail as it moves).
static func glitter(scale := 1.0) -> CPUParticles2D:
	var g := CPUParticles2D.new()
	g.name = "Glitter"
	g.amount = 10
	g.lifetime = 0.7
	g.local_coords = false
	g.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	g.emission_sphere_radius = 7.0 * scale
	g.position = Vector2(0, -10.0 * scale)
	g.direction = Vector2(0, -1)
	g.spread = 60.0
	g.initial_velocity_min = 4.0 * scale
	g.initial_velocity_max = 16.0 * scale
	g.gravity = Vector2(0, 14.0 * scale)
	g.scale_amount_min = 1.0 * scale
	g.scale_amount_max = 2.2 * scale
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.95, 0.6, 0.95))
	ramp.set_color(1, Color(1.0, 0.75, 0.2, 0.0))
	g.color_ramp = ramp
	g.z_index = 1
	return g


static func golden(v: int) -> bool:
	return v >= GOLDEN_FROM and v < GOLDEN_FROM + GOLDEN


## The golden sprout hidden somewhere in world `w` (0-7).
static func golden_of_world(w: int) -> int:
	return GOLDEN_FROM + clampi(w, 0, GOLDEN - 1)


## The sprout a player's HUD card shows for their parade: a golden one if one's following them
## (whatever else is), else the one that joined last (-1: none following).
static func shown_of(parade: Array) -> int:
	for v in parade:
		if golden(int(v)):
			return int(v)
	return int(parade.back()) if not parade.is_empty() else -1
const MAX_PER_PLAYER := 12
const STEP := 6.0            # a trail point every this many px the leader moves sideways
const GAP := 5               # trail points between two sprouts in a line (an even 30 px apart)
const CLEAR := 26.0          # a sprout stays at least this far (and each next one this much more) from its leader
const TRAIL := 80            # points kept per leader (MAX_PER_PLAYER * GAP, plus spare)
const CROWD := 6             # past this many in a line, sprouts shrink a little to keep the screen clear

var world: World
var enabled := false           # a normal level (not a minigame / editor playtest): the parade comes along
var _trails: Dictionary = {}   # slot -> PackedVector2Array (feet positions, newest last)
var _lines: Dictionary = {}    # slot -> Array[Sprout]
var _cheered := false


func _init(p_world: World) -> void:
	world = p_world
	z_index = -1  # behind the players
	name = "Followers"


## The sprouts each player brought from earlier levels, lined up behind them.
func bring_parade() -> void:
	enabled = true
	for p in world.players:
		var list: Array = Session.parade.get(p.slot, [])
		for v in list:
			add(p.position + Vector2(-30.0 * p.facing, 0), int(v), p)


## Save who's following whom for the next level.
func store_parade() -> void:
	if not enabled:
		return
	Session.parade.clear()
	for slot in _lines:
		var vs: Array = []
		for s: Sprout in _lines[slot]:
			vs.append(s.variant)
		if not vs.is_empty():
			Session.parade[slot] = vs
		Session.set_pets_on(int(slot), vs)  # (kept between sessions)


func add(at: Vector2, variant: int, leader: Player) -> void:
	if leader == null:
		return
	var s := Sprout.new(posmod(variant, VARIANTS))
	s.position = at
	add_child(s)
	_line(leader.slot).append(s)
	_trim(leader.slot)


## The nearest player still in play (rescues go to them).
func nearest_leader(at: Vector2) -> Player:
	var best: Player = null
	var best_d := INF
	for p in world.players:
		if p.dead or p.is_warping():
			continue
		var d := p.position.distance_squared_to(at)
		if d < best_d:
			best = p
			best_d = d
	return best


## A player dropped out (World.drop_out): their sprouts go home with them (they're never handed to
## anyone else) and every other line moves to its new slot.
func renumber(gone: int, remap: Dictionary) -> void:
	var lines := {}
	var trails := {}
	for k in _lines:
		if remap.has(k):
			lines[remap[k]] = _lines[k]
			if _trails.has(k):
				trails[remap[k]] = _trails[k]
	var left: Array = _lines.get(gone, [])
	_lines = lines
	_trails = trails
	for s: Sprout in left:
		s.leave()


func count(slot: int) -> int:
	return _line(slot).size()


## The kinds following `slot` right now, in the order they joined (the HUD card's sprout icon).
func kinds(slot: int) -> Array:
	var vs: Array = []
	for s: Sprout in _line(slot):
		if is_instance_valid(s):
			vs.append(s.variant)
	return vs


static var live: Followers  # the level's parade, while one's on (the HUD reads it)


func _enter_tree() -> void:
	live = self


func _exit_tree() -> void:
	if live == self:
		live = null


func _line(slot: int) -> Array:
	if not _lines.has(slot):
		_lines[slot] = []
	return _lines[slot]


## Lines are capped: the oldest sprout waves goodbye and heads home.
func _trim(slot: int) -> void:
	var line := _line(slot)
	while line.size() > MAX_PER_PLAYER:
		var s: Sprout = line.pop_front()
		s.leave()


func _process(delta: float) -> void:
	var cheering := world.state == World.State.RESULTS and not world._game_over
	if cheering and not _cheered and get_child_count() > 0:
		_cheered = true
		Sfx.play(&"cheer")
	for p in world.players:
		var line := _line(p.slot)
		if line.is_empty():
			continue
		if p.dead or p.is_warping():  # your sprouts are yours alone: gone with you, back when you are
			for s: Sprout in line:
				if s.visible:
					if p.dead:
						Vfx.spawn("poof", s.global_position + Vector2(0, -10))
					s.visible = false
			_trails.erase(p.slot)
			continue
		for s: Sprout in line:
			if not s.visible:  # (respawned, or out of the pipe: they pop back in by you)
				s.position = p.global_position + Vector2(-30.0 * p.facing, Tuning.FEET_Y)
				s.visible = true
		var feet := p.global_position + Vector2(0, Tuning.FEET_Y)
		var trail: PackedVector2Array = _trails.get(p.slot, PackedVector2Array())
		# The trail only grows with sideways movement, so jumping (or bobbing) in place
		# doesn't pile points on one spot and bunch the whole line up there.
		if trail.is_empty() or absf(trail[trail.size() - 1].x - feet.x) > STEP:
			trail.append(feet)
			if trail.size() > TRAIL:
				trail = trail.slice(trail.size() - TRAIL)
		_trails[p.slot] = trail
		var small := 0.9 if line.size() <= CROWD else 0.75
		for i in line.size():
			var s: Sprout = line[i]
			var k := trail.size() - 1 - (i + 1) * GAP
			var goal := trail[maxi(k, 0)] if not trail.is_empty() else feet
			if k < 0:  # not enough trail yet: line up evenly behind its oldest point
				goal += Vector2(-p.facing * STEP * float(-k), 0)
			if absf(goal.x - feet.x) < CLEAR * (i + 1) and absf(goal.y - feet.y) < 40.0:  # never inside their leader: behind them
				goal.x = feet.x - p.facing * CLEAR * (i + 1)
			var big := GOLDEN_SCALE if golden(s.variant) else 1.0
			s.sprite.scale = Vector2(small, small) * big
			s.follow(goal, delta, cheering)


class Sprout extends Node2D:
	var variant := 0
	var sprite: AnimatedSprite2D
	var _t := 0.0
	var _leaving := -1.0

	func _init(v: int) -> void:
		variant = v
		sprite = Art.sprite("sprout_v%d" % v, "happy")
		sprite.scale = Vector2(0.9, 0.9) * (Followers.GOLDEN_SCALE if Followers.golden(v) else 1.0)
		add_child(sprite)
		if Followers.golden(v):
			add_child(Followers.glitter())
		_t = float(v) * 0.7  # so a line doesn't hop in lockstep

	func follow(goal: Vector2, delta: float, cheering: bool) -> void:
		if _leaving >= 0.0:
			return
		_t += delta
		var before := position
		position = position.lerp(goal, 1.0 - exp(-10.0 * delta))
		var moving := position.distance_to(before) > 0.6
		if before.x != position.x and absf(position.x - before.x) > 0.3:
			sprite.flip_h = position.x < before.x
		var anim := &"happy" if cheering else (&"hop" if moving else &"idle")
		if sprite.animation != anim:
			sprite.play(anim)
		var hop := absf(sin(_t * (8.0 if cheering else 11.0)))
		sprite.position.y = -hop * (14.0 if cheering else 6.0) if cheering or moving else 0.0

	func leave() -> void:
		_leaving = 0.0
		sprite.play(&"happy")
		var tw := create_tween()
		tw.tween_property(self, "position:y", position.y - 60.0, 0.8)
		tw.parallel().tween_property(self, "modulate:a", 0.0, 0.8)
		tw.tween_callback(queue_free)
