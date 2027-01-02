class_name Followers extends Node2D

## Rescued sprouts trail behind the player who saved them in a little conga
## line, retracing their steps (jumps included), and cheer at the goal. The line has the islands' three lanes
## (MapFollowers.Lane): winged pets fly along over everyone's heads, the rest are on the ground (afloat on
## water), and sea pets swim along under the water after a leader who's in it. Every
## kind you free joins your collection (Session.pets_of); the ones following
## you (Session.parade, up to MAX_PER_PLAYER, picked in the inventory's Pets
## tab) come along to every level and the map, and are saved.
## Presentation only: nothing here feeds back into the simulation, so they
## never touch online sync.

const VARIANTS := 119
## Cages only ever hold the first CAGE_VARIANTS; the next SHOP_PETS are sold in the map's shop; the
## last HIDDEN are hidden, one in each world (never in a cage or the shop). Gold isn't a kind of pet: any of them turns
## gold by growing up (PetGrowth).
const CAGE_VARIANTS := 58
const SHOP_PETS := 20
const HIDDEN_FROM := CAGE_VARIANTS + SHOP_PETS
const HIDDEN := 8
## Pets everyone has from the start, free (Session.pets_of always includes them): Tiel the cockatiel.
## Numbered after the hidden ones - a save keeps pets by number, so new ones go on the end.
const STARTERS: Array[int] = [HIDDEN_FROM + HIDDEN]
## Every sprout's name (tools/make_sprites.py SPROUTS draws them, in this order).
const NAMES: Array[String] = ["Sprout", "Daisy", "Leafy", "Shroomy", "Acorn", "Bowie", "Prince", "Beanie",
	"Starlet", "Berry", "Seedling", "Gem", "Uni", "Wizzy", "Bucky", "Snailey", "Plume", "Blossom",
	"Kitty", "Bunbun", "Ribbit", "Draco", "Boo", "Bolt", "Zorbie", "Waddle", "Buzz", "Inky",
	"Rex", "Foxy", "Hoot", "Gloop", "Jack", "Prickles", "Frosty", "Jelly", "Twinkle", "Digger",
	"Nibbles", "Biscuit", "Bamboo", "Gumtree", "Truffle", "Woolly", "Cheeky", "Leo", "Bruno", "Peep",
	"Squeak", "Bandit", "Shelly", "Spike", "Bambi", "Puddle", "Fang", "Splash", "Pebbles", "Pinch",
	"Blaze", "Tusk", "Lotl", "Capy", "Rusty", "Llamo", "Flossie", "Regal", "Moby", "Octo",
	"Chomp", "Stripes", "Zigzag", "Trunky", "Polly", "Snooze", "Gryff", "Kitsu", "Midas", "Prism",
	"Posy", "Flurry", "Pippin", "Cobalt", "Tex", "Pearl", "Sahara", "Nova",  # (one hidden in each world)
	"Tiel",
	# the bosses' pets (Session.BOSS_PETS)
	"Clucky", "Gloopy", "Frostbite", "Wisp", "Rattles", "Ember", "Toro", "Patches", "Sphinxy", "Zorbo",
	# the secret pets (CODE_PETS)
	"LazyLlama", "AnnaBanana",
	# the wild pets (WILD_FROM on)
	"Snowball", "Misty", "Jingle", "Koda", "Yuki", "Wally", "Pounce", "Flake", "Fluffy", "Mango",
	"Skye", "Flutter", "Pegs", "Talon", "Billy", "Moo", "Clover", "Puff", "Bubbles", "Dotty"]
## The bosses' own pets: beat a boss and everyone playing gets its pet (Session.BOSS_PETS: which is whose).
const BOSS_FROM := 87
const BOSS_PET_COUNT := 10
## The secret pets: say one's name in chat, like a code, and everyone playing gets it (Net.pet_code).
const CODE_PETS: Array[int] = [97, 98]
## The wild pets: a couple visit the Pet Sanctuary's habitats each day; a treat makes one a friend (PetSanctuary.befriend).
const WILD_FROM := 99
const WILD := 20


static func wild(v: int) -> bool:
	return v >= WILD_FROM and v < WILD_FROM + WILD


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
	if wild(v):
		return "A wild pet: look out for it at the Pet Sanctuary, and bring a treat"
	if boss_pet(v):
		return "A boss's own pet: beat its boss to meet it"
	if shop_only(v):
		var w := Seeds.home(v)
		return "Sold in the shop in %s: %d %ss" % [str(Session.WORLDS[w].name), Session.seed_price(v), str(Session.SEED_NAMES[w])]
	return "It's hidden somewhere in %s: find it to meet it" % str(Session.WORLDS[v - HIDDEN_FROM].name) if hidden(v) else "Free this one from a cage to meet it"


static func boss_pet(v: int) -> bool:
	return v >= BOSS_FROM and v < BOSS_FROM + BOSS_PET_COUNT


static func shop_only(v: int) -> bool:
	return v >= CAGE_VARIANTS and v < HIDDEN_FROM


static func starter(v: int) -> bool:
	return STARTERS.has(v)


## Every pet the shop sells, in order.
static func shop_pets() -> Array[int]:
	var out: Array[int] = []
	for v in VARIANTS:
		if shop_only(v):
			out.append(v)
	return out


## A golden pet's trail (PetGrowth.Stage.GOLDEN; the later stages' in their own colours: sparkle_ramp): a few tiny sparkles drifting off behind it (left in the world, so
## they trail as it moves).
static func glitter(scale := 1.0, stage := PetGrowth.Stage.GOLDEN) -> CPUParticles2D:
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
	if stage > PetGrowth.Stage.GOLDEN:  # (its own colours, each fading out as the gold does)
		g.color_initial_ramp = PetGrowth.sparkle_ramp(stage)
		ramp.set_color(0, Color(1, 1, 1, 0.95))
		ramp.set_color(1, Color(1, 1, 1, 0.0))
		g.amount = 16
	g.color_ramp = ramp
	g.z_index = 1
	return g


static func hidden(v: int) -> bool:
	return v >= HIDDEN_FROM and v < HIDDEN_FROM + HIDDEN


## The pet hidden somewhere in world `w` (0-7).
static func hidden_of_world(w: int) -> int:
	return HIDDEN_FROM + clampi(w, 0, HIDDEN - 1)


## The pets `slot`'s HUD card takes turns through, of those following: the ones grown up to gold or rainbow if any are
## (they've earned the spot), else all of them. Each kind once.
static func on_card(slot: int, parade: Array) -> Array[int]:
	var all: Array[int] = []
	var grown_up: Array[int] = []
	for v: Variant in parade:
		if not all.has(int(v)):
			all.append(int(v))
			if PetGrowth.stage_of(slot, int(v)) >= PetGrowth.Stage.GOLDEN:
				grown_up.append(int(v))
	return all if grown_up.is_empty() else grown_up


## A burst of paper bits in `colours` (a pet's own: PetGrowth.colours) round `at`: a trick, a cuddle, a level. Gone by itself.
static func confetti(parent: Node, at: Vector2, colours: PackedColorArray, n := 14) -> void:
	var g := CPUParticles2D.new()
	g.name = "Confetti"
	g.amount = n
	g.lifetime = 0.9
	g.one_shot = true
	g.explosiveness = 0.95
	g.local_coords = false
	g.direction = Vector2(0, -1)
	g.spread = 70.0
	g.initial_velocity_min = 70.0
	g.initial_velocity_max = 170.0
	g.gravity = Vector2(0, 260)
	g.angular_velocity_min = -400.0
	g.angular_velocity_max = 400.0
	g.scale_amount_min = 2.0
	g.scale_amount_max = 4.5
	g.color_initial_ramp = PetGrowth.steps_of(colours)
	g.color_ramp = PetGrowth.fade_ramp()
	g.position = at
	g.z_index = 2
	parent.add_child(g)
	g.finished.connect(g.queue_free)
	g.emitting = true


const MAX_PER_PLAYER := 12
const STEP := 6.0            # a trail point every this many px the leader moves sideways
const GAP := 5               # trail points between two sprouts in a line (an even 30 px apart)
const CLEAR := 26.0          # a sprout stays at least this far (and each next one this much more) from its leader
const TRAIL := 80            # points kept per leader (MAX_PER_PLAYER * GAP, plus spare)
const SKY_H := 84.0          # the sky lane: this high over the ground lane's feet, clear of the players' heads
const AFLOAT := 9.0          # a floating pet sits this deep in the water
const UNDER := 34.0          # a sea pet swims at least this deep (or as deep as its leader)
const CROWD := 6             # past this many in a line, sprouts shrink a little to keep the screen clear

var world: World
var enabled := false           # a normal level (not a minigame / editor playtest): the parade comes along
var _trails: Dictionary = {}   # slot -> PackedVector2Array (feet positions, newest last)
var _lines: Dictionary = {}    # slot -> Array[Sprout]
var _cheered := false
var _still: Dictionary = {}   # slot -> seconds since the leader last went anywhere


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


## A line with one of each kind in it (older saves could hold the same pet several times over).
static func once(list: Array) -> Array:
	var out := []
	for v: Variant in list:
		if not out.has(posmod(int(v), VARIANTS)):
			out.append(posmod(int(v), VARIANTS))
	return out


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
	for o: Sprout in _line(leader.slot):  # (one of each kind: the one you have is glad of it, no second one joins)
		if is_instance_valid(o) and o.variant == posmod(variant, VARIANTS):
			Vfx.spawn("sparkle", o.position, -1, {scale = 1.0})
			return
	var s := Sprout.new(posmod(variant, VARIANTS))
	s.grow(PetGrowth.stage_of(leader.slot, s.variant))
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
		if p.pet_sniff > 0 and not p.dead:
			_sniff(p, line, delta)
		_cuddling(p, line, delta)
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
		# (In the water it grows with swimming up and down too.)
		if trail.is_empty() or absf(trail[trail.size() - 1].x - feet.x) > STEP or p.in_water and trail[trail.size() - 1].distance_to(feet) > STEP * 2.0:
			trail.append(feet)
			_still[p.slot] = 0.0
			if trail.size() > TRAIL:
				trail = trail.slice(trail.size() - TRAIL)
		_trails[p.slot] = trail
		_still[p.slot] = float(_still.get(p.slot, 0.0)) + delta
		var rest: bool = p.grounded and float(_still[p.slot]) > 0.25
		var small := 0.9 if line.size() <= CROWD else 0.75
		var in_lane := [0, 0, 0]  # (each lane a single file of its own, up behind the leader)
		for s: Sprout in line:
			s.lane = MapFollowers.Lane.SKY if s.flier else (MapFollowers.Lane.UNDER if s.sea and p.in_water else MapFollowers.Lane.GROUND)
			var i: int = in_lane[s.lane]
			in_lane[s.lane] = i + 1
			var k := trail.size() - 1 - (i + 1) * GAP
			var goal := trail[maxi(k, 0)] if not trail.is_empty() else feet
			if k < 0:  # not enough trail yet: line up evenly behind its oldest point
				goal += Vector2(-p.facing * STEP * float(-k), 0)
			if absf(goal.x - feet.x) < CLEAR * (i + 1) and absf(goal.y - feet.y) < 40.0:  # never inside their leader: behind them
				goal.x = feet.x - p.facing * CLEAR * (i + 1)
			var big := 1.0
			s.sprite.scale = Vector2(small, small) * big * s.grown
			s.resting = rest
			if rest and not p.in_water:  # (their leader's stood still: nobody hangs in the air where a jump went over)
				goal.y = _ground_under(goal, feet)
			s.follow(_in_its_lane(s, goal), delta, cheering)


## Pet `v` in `slot`'s line gained a level (PetGrowth.say): a sparkle, or for a whole new stage a proper to-do.
func grew(slot: int, v: int, new_stage: bool) -> void:
	for s: Sprout in _line(slot):
		if not is_instance_valid(s) or s.variant != v:
			continue
		s.grow(PetGrowth.stage_of(slot, v))
		if not s.visible:
			return
		Vfx.spawn("sparkle", s.global_position + Vector2(0, -16), -1, {scale = 1.2 if new_stage else 0.8})
		if new_stage:
			s.show_off()
			confetti(self, s.position + Vector2(0, -18), PetGrowth.colours(v, PetGrowth.stage_of(slot, v)), 40)
			Sfx.play(&"star", s.global_position, 1.2)
			Vfx.spawn("firework_a", s.global_position + Vector2(0, -60))
		else:
			confetti(self, s.position + Vector2(0, -18), PetGrowth.colours(v, PetGrowth.stage_of(slot, v)))
			Sfx.play(&"pop", s.global_position, 1.6)
		return


const CUDDLE_REACH := 130.0
var _cuddle: Dictionary = {}  # slot -> seconds they've crouched still


## Crouched still by their pets: the nearest one gets a cuddle, hearts and all. Only shows.
func _cuddling(p: Player, line: Array, delta: float) -> void:
	if p.mode != Player.Mode.CROUCH or p.dead or not p.grounded or absf(p.velocity.x) > 10.0 or p.carried != null:
		_cuddle.erase(p.slot)
		return
	var t := float(_cuddle.get(p.slot, 0.0)) + delta
	_cuddle[p.slot] = t
	if t < PetGrowth.CUDDLE_AFTER:
		return
	_cuddle[p.slot] = t - PetGrowth.CUDDLE_EACH
	var best: Sprout = null
	for s: Sprout in line:
		if is_instance_valid(s) and s.visible and s.global_position.distance_to(p.global_position) < CUDDLE_REACH \
				and (best == null or s.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = s
	if best != null:
		best.cuddled()
		Vfx.spawn("hearts", best.global_position + Vector2(0, -26), -1, {scale = 0.6})
		Sfx.play(&"pop", best.global_position, 1.7)


const SMELLS := ["secret_hat", "chest", "captive", "golden_sprout", "medal", "scroll"]
var _nose: Dictionary = {}  # slot -> seconds to its next sniff
var _smelt: Dictionary = {}  # [slot, entity id] -> said already


## A buddy with a nose for secrets (PetGrowth's "sniff"): a trail of sparkles runs from it the way the nearest one is -
## hidden things, or treasure buried in the ground (PetDigs) - quicker and higher the nearer you are, and it says so when
## you're right on top of it. Only shows: nothing in the game is any different for it.
func _sniff(p: Player, line: Array, delta: float) -> void:
	_nose[p.slot] = float(_nose.get(p.slot, 1.0)) - delta
	if float(_nose[p.slot]) > 0.0:
		return
	_nose[p.slot] = SNIFF_SLOW
	var buddy: Sprout = null
	var who := PetGrowth.sniffer_of(p.slot)
	for s: Sprout in line:
		if is_instance_valid(s) and s.visible and s.variant == who:
			buddy = s
	if buddy == null:
		return
	var reach := PetGrowth.sniff_reach(p.pet_sniff)
	var best := Vector2.INF
	var best_d := reach
	var key: Array = []
	for e in world.entities:
		if e.alive and e.type in SMELLS and e.get(&"opened") != true:
			var d := e.position.distance_to(p.position)
			if d < best_d:
				best = e.position
				best_d = d
				key = [p.slot, e.id]
	var buried := false
	if world.digs != null:
		world.digs.show_near(p.position, reach)
		var dig: Variant = world.digs.nearest(p.position, best_d)
		if dig != null:
			best = dig
			best_d = (dig as Vector2).distance_to(p.position)
			key = [p.slot, dig]
			buried = true
	if best == Vector2.INF:
		return
	var warm := 1.0 - clampf(best_d / reach, 0.0, 1.0)
	_nose[p.slot] = lerpf(SNIFF_SLOW, SNIFF_FAST, warm)
	var from := buddy.global_position + Vector2(0, -22)
	var way := best + Vector2(0, -16) - from
	for k in 3:
		if way.length() > 34.0 * k + 10.0:
			Vfx.spawn("sparkle", from + way.limit_length(40.0 + 46.0 * k), -1, {scale = 0.8 - 0.16 * k})
	buddy.hop_once()
	_say_smell(world.hud, p.slot, buddy.variant, key, buried, best_d < PetDigs.REACH_2D * 1.3, _smelt)
	if warm > 0.5:
		Sfx.play(&"pop", buddy.global_position, 1.4 + warm * 0.8)


const SNIFF_SLOW := 1.3  # seconds between two sniffs with the thing as far off as it can smell...
const SNIFF_FAST := 0.4  # ...and right by it


## What a sniffer has to say about what it smells (`key`), once as it catches the scent and once as you're there.
static func _say_smell(hud: Hud, slot: int, v: int, key: Array, buried: bool, here: bool, said: Dictionary) -> void:
	var now := 2 if here and buried else 1
	if hud == null or int(said.get(key, 0)) >= now:
		return
	said[key] = now
	var pet: String = NAMES[v]
	var words := "%s smells a secret nearby!" % pet
	if now == 2:
		words = "%s: right here! Crouch to dig" % pet
	elif buried:
		words = "%s smells buried treasure! Follow the sparkles" % pet
	hud.flash(words, 2.4, Hud.pet_icon(v), Session.color_of(slot))


## The ground under a spot on the trail that's in the air: the first floor below it, or (none near, or the leader's on
## something moving) no higher than the leader's feet.
func _ground_under(goal: Vector2, feet: Vector2) -> float:
	var level: Level = world.level
	if level == null:
		return goal.y
	if level.can_stand_at(feet + Vector2(0, 4.0)):
		var c := Level.cell_of(goal + Vector2(0, -2.0))
		for k in 9:
			if level.in_water(Vector2(goal.x, (c.y + k + 0.5) * Level.TILE)):
				return (c.y + k + 0.5) * Level.TILE
			if level.can_stand_at(Vector2(goal.x, (c.y + k + 0.5) * Level.TILE)):
				return maxf(goal.y, float(c.y + k) * Level.TILE)
	return maxf(goal.y, feet.y)


## A pet's spot on the trail, moved into its lane: up in the air, afloat, or under the water.
func _in_its_lane(s: Sprout, goal: Vector2) -> Vector2:
	var level: Level = world.level
	if level == null:
		return goal
	var probe := goal - Vector2(0, 6.0)
	var top := goal.y  # the ground, or the water's top over it
	s.wet = level.in_water(probe)
	if s.wet:
		top = probe.y - level.liquid_depth(probe)
	if s.lane == MapFollowers.Lane.SKY:
		var up := minf(goal.y, top) - SKY_H
		var air := top - 4.0 if s.wet else goal.y - 4.0
		while up < air - Level.TILE * 0.5 and _blocked(goal.x, up, air):  # (a low ceiling: as high as it can)
			up += Level.TILE * 0.5
		s.wet = level.in_water(Vector2(goal.x, up))
		return Vector2(goal.x, up)
	if not s.wet:
		return goal
	if s.sea:  # (a sea pet swims wherever its spot is water: with its leader, or along behind them)
		s.lane = MapFollowers.Lane.UNDER
		return Vector2(goal.x, maxf(goal.y - 14.0, top + UNDER) if level.in_water(Vector2(goal.x, top + UNDER)) else goal.y - 4.0)
	return Vector2(goal.x, top + AFLOAT)


## Anything solid in the way between a flying pet's spot and what it's over?
func _blocked(x: float, up: float, low: float) -> bool:
	for cy in range(floori((up - 24.0) / Level.TILE), floori(low / Level.TILE) + 1):
		if world.level.is_solid_cell(Vector2i(floori(x / Level.TILE), cy)):
			return true
	return false


class Sprout extends Node2D:
	var variant := 0
	var flier := false  # a winged pet: the lane over everyone's heads (MapFollowers.FLY_KINDS)
	var sea := false    # a sea pet: swims under the water (SEA_KINDS)
	var lane := 0       # MapFollowers.Lane
	var wet := false    # its spot's in the water: afloat, or swimming
	var sprite: AnimatedSprite2D
	var _t := 0.0
	var _leaving := -1.0
	var stage := 0       # how far it's grown up (PetGrowth.Stage)...
	var grown := 1.0     # ...and how much bigger for it
	var resting := false # its leader's standing about: time for a trick
	var _tilt := 0.0
	var _trick := -1.0   # how far through a trick (0-1), -1 none
	var _which := 0
	var _tricks := 0
	var _wait := 4.0
	var _hop := 0.0
	var _shine: CPUParticles2D
	var _aura: Node2D    # what goes round it from Crystal on (PetAura)

	## Its size, its coat and its sparkles for how far it's grown.
	func grow(to: int) -> void:
		if to == stage:
			return
		stage = to
		grown = PetGrowth.STAGE_SIZE[to]
		sprite.material = PetGrowth.coat(to, variant)
		if _shine != null:
			_shine.queue_free()
			_shine = null
		if to >= PetGrowth.Stage.GOLDEN:
			_shine = Followers.glitter(1.0, to)
			add_child(_shine)
		if _aura != null:
			_aura.queue_free()
		_aura = PetAura.flat(to, sprite.sprite_frames)
		if _aura != null:
			sprite.add_child(_aura)

	func show_off() -> void:
		_which = maxi(PetGrowth.TRICKS[stage] - 1, 0)  # (its newest)
		_trick = 0.0

	func hop_once() -> void:
		_hop = 1.0

	var _cuddles := 0

	## A happy hop; every third one, a trick if it knows any.
	func cuddled() -> void:
		_cuddles += 1
		if stage >= PetGrowth.Stage.KID and _cuddles % 3 == 0:
			show_off()
		else:
			hop_once()

	## Its tricks, on top of however it's sat, afloat or flying (PetGrowth.trick).
	func _perform(delta: float, cheering: bool, moving: bool) -> void:
		sprite.position.x = 0.0
		if _hop > 0.0:
			_hop = maxf(_hop - delta * 3.5, 0.0)
			sprite.position.y -= sin(_hop * PI) * 12.0
		if _trick < 0.0:
			if stage < PetGrowth.Stage.KID or moving or not (resting or cheering):
				return
			_wait -= delta * (4.0 if cheering else 1.0)
			if _wait > 0.0:
				return
			_which = _tricks % maxi(PetGrowth.TRICKS[stage], 1)
			_tricks += 1
			_wait = PetGrowth.trick_wait(variant, _tricks)
			_trick = 0.0
			if stage >= PetGrowth.Stage.GROWN and get_parent() != null:  # (a grown pet's tricks come with a little flourish)
				Followers.confetti(get_parent(), position + Vector2(0, -18), PetGrowth.colours(variant, stage), 8)
		_trick += delta / PetGrowth.TRICK_TIMES[_which]
		if _trick >= 1.0:
			_trick = -1.0
			return
		var k := PetGrowth.trick(_which, _trick)
		sprite.position.y -= k.x * 30.0
		sprite.scale.x *= cos(k.y)
		if k.z != 0.0:  # (round its middle, not its feet)
			var turn := -k.z if sprite.flip_h else k.z
			var mid := Vector2(0, sprite.offset.y * sprite.scale.y)
			sprite.position += mid - mid.rotated(turn)
			sprite.rotation = _tilt + turn

	func _init(v: int) -> void:
		variant = v
		var kind: String = str(PropModels.PETS[v][2]) if v < PropModels.PETS.size() else ""
		flier = kind in MapFollowers.FLY_KINDS
		sea = kind in MapFollowers.SEA_KINDS
		sprite = Art.sprite("sprout_v%d" % v, "happy")
		sprite.scale = Vector2(0.9, 0.9)
		add_child(sprite)
		_t = float(v) * 0.7  # so a line doesn't hop in lockstep

	func follow(goal: Vector2, delta: float, cheering: bool) -> void:
		if _leaving >= 0.0:
			return
		var was := position
		_step(goal, delta, cheering)
		_perform(delta, cheering, position.distance_to(was) > 0.6)

	func _step(goal: Vector2, delta: float, cheering: bool) -> void:
		_t += delta
		var before := position
		position = position.lerp(goal, 1.0 - exp(-10.0 * delta))
		var moving := position.distance_to(before) > 0.6
		if before.x != position.x and absf(position.x - before.x) > 0.3:
			sprite.flip_h = position.x < before.x
		var anim := &"happy" if cheering else (&"hop" if moving else &"idle")
		if sprite.animation != anim:
			sprite.play(anim)
		var way := position - before
		var tilt := 0.0
		if lane == MapFollowers.Lane.SKY:  # (gliding, bobbing on its wings, leaning into the way it goes)
			sprite.position.y = sin(_t * 3.2) * (9.0 if cheering else 4.0)
			tilt = clampf(way.x / maxf(delta, 0.001) * 0.0008, -0.22, 0.22)
			_lean(tilt, delta)
			return
		if wet:
			var under := lane == MapFollowers.Lane.UNDER
			sprite.position.y = sin(_t * (1.8 if under else 2.6)) * (3.0 if under else 2.0)
			if under and moving:  # (swimming: nose the way it goes, its body waving)
				tilt = clampf(atan2(way.y, absf(way.x)), -0.9, 0.9) * (-1.0 if sprite.flip_h else 1.0) + sin(_t * 9.0) * 0.16
			else:  # (afloat: rocking)
				tilt = sin(_t * (4.5 if moving else 2.2)) * (0.16 if moving else 0.08)
			_lean(tilt, delta)
			return
		_lean(0.0, delta)
		var hop := absf(sin(_t * (8.0 if cheering else 11.0)))
		sprite.position.y = -hop * (14.0 if cheering else 6.0) if cheering or moving else 0.0

	func _lean(to: float, delta: float) -> void:
		_tilt = lerp_angle(_tilt, to, 1.0 - exp(-12.0 * delta))
		sprite.rotation = _tilt

	func leave() -> void:
		_leaving = 0.0
		sprite.play(&"happy")
		var tw := create_tween()
		tw.tween_property(self, "position:y", position.y - 60.0, 0.8)
		tw.parallel().tween_property(self, "modulate:a", 0.0, 0.8)
		tw.tween_callback(queue_free)
