class_name PetSanctuary extends RefCounted

## The Pet Sanctuary (maps/pet_sanctuary.json), the island in the middle of the sea: every pet its visitors have ever met lives
## here, each sort in its own habitat (HOMES; the map's "habitats"), unless it's out following somebody. Walk up to one, look at
## it and hold Grab (a ring fills): cuddle it, play fetch, give it a treat, bring it along or make it your buddy (PetMenu). The Pet Box in the plaza
## swaps your whole line, and rings the bell that calls everyone to the plaza (BoxMenu).
## Simulation: who lives here, where they potter about (plain sums of a clock each, held while somebody's by them), what's
## being played. How they look isn't.

const NAME := "Pet Sanctuary"
const STOP := 3.0           # this close it stops to look up at you, and you can talk to it...
const LOOK := 0.6           # ...looking at it (you, or your camera: the cosine of how far off it is)...
const HOLD := 1.0           # ...and holding Grab this long
const ROAM := 2.6           # how far from its own spot it potters
const BOX_REACH := 3.2
const FETCH := 3.0          # seconds a game of fetch takes...
const FETCH_FAR := 7.0      # ...and how far the ball goes
const CUDDLE := 2.6         # a cuddle: it runs up to you, three nuzzles, and back
const FETCH_XP := 25
const CUDDLE_XP := 6
const FETCH_WAIT := 90.0    # seconds before it learns anything from another game...
const CUDDLE_WAIT := 45.0   # ...or cuddle (it's always happy to)
const WILD_A_DAY := 2       # how many new wild friends each habitat has to make in a day
const PARTY := 26.0         # the bell: this long in the plaza...
const PARTY_WALK := 5.0     # ...of which this long to get there, and back
const SHOWN := 42           # views out at once...
const SHOWN_PHONE := 24
const MODELS := 16          # ...and how many of them as 3D models
const MODELS_PHONE := 7
const FAR := 62.0
const MODEL_FAR := 32.0

## Which habitat each sort of pet lives in (PropModels.PETS' kinds); sea pets in the lagoon, winged ones on the roost, if
## nothing's said, anything else in the garden.
const HOMES := {
	"snow": ["penguin", "snowman", "frostling", "beanie", "narwhal",
		"polarbear", "arcticfox", "reindeer", "husky", "yeti", "walrus", "snowleopard", "snowflake"],
	"farm": ["pig", "sheep", "chick", "duckling", "calf", "kingchick", "puppy", "hamster", "mouse", "cat", "bow", "goat", "dairycow", "donkey"],
	"woods": ["fox", "raccoon", "bear", "panda", "koala", "fawn", "redpanda", "hedgehog", "mole", "sloth", "kitsune", "antlers", "acorn", "mushroom", "owl"],
	"plains": ["lion", "tiger", "zebra", "elephant", "cactus", "dino", "sphinx", "llama", "lazyllama", "monkey", "capybara", "flamingo"],
	"wonder": ["ghost", "robot", "alien", "pumpkin", "phantling", "boneling", "zorbling", "slime", "slimeking", "star", "starry", "crystal", "prism", "horn",
		"crown", "hat", "bat", "annabanana"],
	"garden": ["bee", "bunny", "peacock", "ladybug"],
	"sea": ["piratepup"],
}

var world: Node
var map: MapData
var homes: Array[Dictionary] = []  # {name, sort, at: Vector3 (its middle), r (map units), pets: [every variant that'd live here]}
var pets := {}              # variant -> {v, home, spot: Vector3, clock, cuddle_wait, fetch_wait, play: {}, hi: slot or -1}
var here: Array[int] = []   # who's at home just now, in order
var wild: Array[int] = []   # the wild ones visiting today (befriend)
var party := 0.0            # seconds of the plaza party left
var _ask := {}              # slot -> "box" / "line": what to open for them next tick
var _look_t := 0


static func is_sanctuary(path: String) -> bool:
	return path == MapScreen.SANCTUARY


static func home_of(v: int) -> String:
	var kind: String = str(PropModels.PETS[v][2])
	for sort: String in HOMES:
		if (HOMES[sort] as Array).has(kind):
			return sort
	return "sea" if kind in MapFollowers.SEA_KINDS else ("sky" if kind in MapFollowers.FLY_KINDS else "garden")


func _init(p_world: Node, p_map: MapData) -> void:
	world = p_world
	map = p_map
	var by := {}
	for h: Variant in map.extra.get("habitats", []):
		by[str(h[1])] = homes.size()
		homes.append({name = str(h[0]), sort = str(h[1]), at = Vector3((float(h[2]) + 0.5) * MapData.CELL, 0, (float(h[3]) + 0.5) * MapData.CELL),
			r = float(h[4]) * MapData.CELL, pets = []})
	if homes.is_empty():
		return
	for v in Followers.VARIANTS:
		(homes[int(by.get(home_of(v), 0))].pets as Array).append(v)
	for i in homes.size():
		var all: Array = homes[i].pets
		for k in all.size():  # (each its own spot, spread evenly: a sunflower's seeds)
			var r := (float(homes[i].r) - ROAM - 1.4) * sqrt((k + 0.5) / all.size())
			var a := 2.39996 * k + i
			pets[all[k]] = {v = all[k], home = i, spot = (homes[i].at as Vector3) + Vector3(DetMath.cos(a) * r, 0, DetMath.sin(a) * r),
				clock = float((int(all[k]) * 37) % 60), cuddle_wait = 0.0, fetch_wait = 0.0, play = {}, hi = -1}
	_count()
	_make_signs()


## The people whose pets live here (not the bots), in slot order.
static func owners() -> Array[int]:
	var out: Array[int] = []
	for e in Session.roster:
		if not BotBrain.is_bot(int(e.get("device", 0))):
			out.append(int(e.slot))
	out.sort()
	return out


## Whose `v` is at home: everyone who's met it and hasn't got it with them.
func home_with(v: int) -> Array[int]:
	return owners().filter(func(s: int) -> bool: return Session.pets_of(s).has(v) and not (Session.parade.get(s, []) as Array).has(v))


## Who's home, again (somebody's line has changed).
func _count() -> void:
	here.clear()
	var met := {}
	for s in owners():
		var line: Array = Session.parade.get(s, [])
		for v: int in Session.pets_of(s):
			if not line.has(v):
				met[v] = true
	_visits()
	for v in Followers.VARIANTS:
		if met.has(v) or wild.has(v):
			here.append(v)


## Which wild pets are visiting today: in each habitat, a couple of those somebody here hasn't made friends with yet,
## the day's own pick (the host's day, so the same for everyone online).
func _visits() -> void:
	wild.clear()
	if Goals.day == "":
		return
	var who := owners()
	for h in homes:
		var left := WILD_A_DAY - _befriended(h)
		if left <= 0:
			continue
		var new_: Array = (h.pets as Array).filter(func(v: int) -> bool:
			return Followers.wild(v) and who.any(func(s: int) -> bool: return not Session.pets_of(s).has(v)))
		new_.sort_custom(func(a: int, b: int) -> bool: return _pick_of(a) < _pick_of(b))
		for v: int in new_.slice(0, left):
			wild.append(v)


static func _pick_of(v: int) -> int:
	return absi(("wild|%s|%d" % [Goals.day, v]).hash()) * 200 + v


## How many of `home`'s wild ones have been made friends with today.
func _befriended(home: Dictionary) -> int:
	var was := str(Session.map_taken.get("wild|" + str(home.sort), ""))
	return int(was.get_slice("|", 1)) if was.contains("|") and was.get_slice("|", 0) == Goals.day else 0


func is_wild(v: int, slot: int) -> bool:
	return wild.has(v) and not Session.pets_of(slot).has(v)


## A treat for a wild one: it's everyone's friend from now on. False: no treat to give, or it isn't wild.
func befriend(slot: int, v: int) -> bool:
	if not is_wild(v, slot) or not PetGrowth.spend_treat(slot):
		return false
	var home: Dictionary = homes[int(pets[v].home)]
	Session.map_taken["wild|" + str(home.sort)] = "%s|%d" % [Goals.day, _befriended(home) + 1]
	Session.find_for_all("pets", v)
	_count()
	var spot := at(v)
	Vfx.spawn("hearts", spot + Vector3(0, 1.1, 0))
	Sfx.play(&"checkpoint", spot)
	world.hud.flash("%s is your friend now!" % Followers.NAMES[v], 4.0, Hud.pet_icon(v), Hud.GOOD)
	_show(v, true)
	return true


func state_values() -> PackedFloat64Array:
	var out := PackedFloat64Array([here.size(), party])
	for v in here:
		var r: Dictionary = pets[v]
		out.append(float(r.clock))
		out.append(float((r.play as Dictionary).get("t", -1.0)))
	for p: MapPlayer in world.players:
		var h: Array = _hold.get(p.slot, [-1, 0.0])
		out.append_array([float(h[0]), float(h[1])])
	return out


# --- Where they are ------------------------------------------------------------------------

func _way(r: Dictionary, k: int) -> Vector3:
	var h := absi(hash(Vector2i(int(r.v) * 131 + 17, k)))
	var a := float(h % 628) * 0.01
	var d := ROAM * (0.35 + float(h / 628 % 100) * 0.0065)
	return (r.spot as Vector3) + Vector3(DetMath.cos(a) * d, 0, DetMath.sin(a) * d)


## Where it is now, on the ground (or the lagoon's water).
func at(v: int) -> Vector3:
	var r: Dictionary = pets[v]
	var t := 6.0 + float(v * 29 % 40) * 0.1
	var k := int(float(r.clock) / t)
	var u := clampf((float(r.clock) / t - k) / 0.55, 0.0, 1.0)
	var p := _way(r, k).lerp(_way(r, k + 1), u * u * (3.0 - 2.0 * u))
	if party > 0.0:
		var g := clampf(minf(PARTY - party, party) / PARTY_WALK, 0.0, 1.0)
		p = p.lerp(_party_spot(v), g * g * (3.0 - 2.0 * g))
	var play: Dictionary = r.play
	if not play.is_empty():
		var f := float(play.t)
		if play.has("cuddle"):
			p = p.lerp(play.to, clampf(minf(f / 0.4, (CUDDLE - f) / 0.5), 0.0, 1.0))
		elif f > 0.35:  # (off after the ball, a sniff at it, and back with it)
			p = p.lerp(play.to, clampf((f - 0.35) / 0.85, 0.0, 1.0) if f < 1.5 else 1.0 - clampf((f - 1.5) / 1.0, 0.0, 1.0))
	p.y = ground_y(p)
	return p


func _party_spot(v: int) -> Vector3:
	var i := maxi(here.find(v), 0)
	var r := 4.6 + sqrt(float(i)) * 0.8
	var a := 2.39996 * i + 1.0
	return plaza() + Vector3(DetMath.cos(a) * r, 0, DetMath.sin(a) * r)


func plaza() -> Vector3:
	return map.cell_top(map.node_cell(map.node("start")))


func box_at() -> Vector3:
	return map.cell_top(map.node_cell(map.node("petbox")))


func ground_y(p: Vector3) -> float:
	var c := map.cell_of(p)
	if map.is_pool(c.x, c.y):
		return map.pool_surface(c)
	return world.visitors.ground_y(p)


# --- The tick --------------------------------------------------------------------------------

var _hold := {}             # slot -> [the pet they're saying hello to, seconds held so far]
var _eye := {}              # slot -> the pet they're looking at


## Before the players move: looking at a pet and holding Grab is a hello.
func tick(dt: float) -> void:
	for slot: int in _ask.keys():  # (out of one menu and into the next)
		if not world._own.is_open(slot):
			world._own.open(_ask[slot])
			_ask.erase(slot)
	_look_t += 1
	if _look_t % 20 == 0:
		_count()
	if party > 0.0:
		party = maxf(party - dt, 0.0)
	for v in here:
		pets[v].hi = -1
	for p: MapPlayer in world.players:
		_hello(p, dt)
	for v in here:
		var r: Dictionary = pets[v]
		r.cuddle_wait = maxf(float(r.cuddle_wait) - dt, 0.0)
		r.fetch_wait = maxf(float(r.fetch_wait) - dt, 0.0)
		if not (r.play as Dictionary).is_empty():
			r.play.t = float(r.play.t) + dt
			if r.play.has("cuddle"):
				if float(r.play.t) >= CUDDLE:
					r.play = {}
			elif float(r.play.t) >= FETCH:
				_fetched(r)
		elif int(r.hi) < 0 and party <= 0.0 and not _talking(v):
			r.clock = float(r.clock) + dt


## The pet `p` looks at looks back; Grab held on it fills the ring (_hold), and a full one's the menu. Let go, or look away,
## and it starts over.
func _hello(p: MapPlayer, dt: float) -> void:
	p.greeting = false
	_eye.erase(p.slot)
	if p.bubble or p.out:
		_hold.erase(p.slot)
		return
	var held: Array = _hold.get(p.slot, [-1, 0.0])
	var v := looked_at(p, int(held[0]))
	var near := v if v >= 0 else nearest(p)
	if near >= 0:
		pets[near].hi = p.slot
	if v < 0 or p.carried != null or p.carrier != null or p.mode == MapPlayer.Mode.CROUCH or world._own.is_open(p.slot) \
			or not (pets[v].play as Dictionary).is_empty():
		_hold.erase(p.slot)
		return
	_eye[p.slot] = v
	if p.input.just(InputFrame.GRAB):
		p.input.pressed &= ~InputFrame.GRAB  # (the hello's, nobody else's)
		_hold[p.slot] = [v, 0.0]
	elif int(held[0]) == v and p.input.is_held(InputFrame.GRAB):
		held[1] = float(held[1]) + dt
		if float(held[1]) >= HOLD:
			_hold.erase(p.slot)
			world._own.open(PetMenu.new(world, p.slot, v))
			return
	else:
		_hold.erase(p.slot)
		return
	p.greeting = true


## The pet near `p` that they, or their camera, look at the straightest (-1: none). `keep`: the one they're on already,
## easier to stay on.
func looked_at(p: MapPlayer, keep := -1) -> int:
	var best := -1
	var best_k := LOOK
	var face := Vector3(p.face_dir.x, 0, p.face_dir.z).normalized()
	var eye := DetMath.yaw(Vector3(0, 0, -1), p.input.yaw)
	for v in here:
		if party <= 0.0 and MapVisitors._flat(p.global_position, pets[v].spot) > STOP + ROAM and (pets[v].play as Dictionary).is_empty():
			continue
		var to := at(v) - p.global_position
		to.y = 0.0
		var d := to.length()
		if d >= STOP:
			continue
		to = to / d if d > 0.5 else face  # (right on top of it: that'll do)
		var k := maxf(to.dot(face), to.dot(eye)) + (0.35 if v == keep else 0.0)
		if k - LOOK > 0.0 and k - d * 0.1 > best_k - STOP * 0.1:
			best = v
			best_k = k - d * 0.1 + STOP * 0.1
	return best


## The pet at home nearest `p`, near enough to look up (-1: none).
func nearest(p: MapPlayer) -> int:
	var best := -1
	var best_d := STOP
	for v in here:
		if party <= 0.0 and MapVisitors._flat(p.global_position, pets[v].spot) > STOP + ROAM and (pets[v].play as Dictionary).is_empty():
			continue  # (its spot's too far off for it to be near)
		var d := MapVisitors._flat(p.global_position, at(v))
		if d < best_d:
			best_d = d
			best = v
	return best


func _talking(v: int) -> bool:
	for s: int in world._own.menus:
		var m: Variant = world._own.menus[s].menu
		if m is PetMenu and (m as PetMenu).v == v:
			return true
	return false


## A ball, thrown the way they're facing: off it goes after it.
func throw_ball(slot: int, v: int) -> void:
	var p := _player(slot)
	if p == null or not (pets[v].play as Dictionary).is_empty():
		return
	var from := at(v)
	var dir := Vector3(from.x - p.global_position.x, 0, from.z - p.global_position.z)
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3(0, 0, 1)
	var to := from + dir * FETCH_FAR
	for k: float in [1.0, 0.7, 0.45, 0.2]:  # (never into the sea)
		to = from + dir * FETCH_FAR * k
		var c := map.cell_of(to)
		if map.ground_at(c.x, c.y) != ".":
			break
	pets[v].play = {t = 0.0, to = to, by = slot, from = p.global_position + Vector3(0, 0.3, 0)}
	Sfx.play(&"throw", from)


func _fetched(r: Dictionary) -> void:
	var by := int(r.play.by)
	r.play = {}
	var spot := at(int(r.v))
	Vfx.spawn("hearts", spot + Vector3(0, 1.1, 0))
	Sfx.play(&"pop", spot, 1.3)
	Achievements.add("pet_play")
	if float(r.fetch_wait) <= 0.0 and Session.pets_of(by).has(int(r.v)):
		r.fetch_wait = FETCH_WAIT
		PetGrowth.teach(by, int(r.v), FETCH_XP)
	_show(int(r.v), true)


## It runs up to them for three good nuzzles (the menu's away by then: it's there to see), and back.
func cuddle(slot: int, v: int) -> void:
	var r: Dictionary = pets[v]
	var p := _player(slot)
	if p == null or not (r.play as Dictionary).is_empty():
		return
	var from := at(v)
	var dir := Vector3(from.x - p.global_position.x, 0, from.z - p.global_position.z)
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3(0, 0, 1)
	p.face_dir = dir
	r.play = {t = 0.0, cuddle = true, by = slot, to = Vector3(p.global_position.x, 0, p.global_position.z) + dir * 0.75}
	if float(r.cuddle_wait) <= 0.0 and Session.pets_of(slot).has(v):
		r.cuddle_wait = CUDDLE_WAIT
		PetGrowth.teach(slot, v, CUDDLE_XP)


## The bell: everyone to the plaza. The day's first one's a treat for every player, too.
func ring() -> void:
	if party > 0.0 or here.is_empty():
		return
	party = PARTY
	var treat := Goals.day != "" and str(Session.map_taken.get("pet_party", "")) != Goals.day
	if treat:
		Session.map_taken["pet_party"] = Goals.day
		PetGrowth.treat_all(2)
	world.hud.flash("Ding ding! Everybody to the plaza!" + ("  2 treats for everyone" if treat else ""), 3.5, Hud.pet_icon(here[0]), Hud.GOOD)
	Sfx.play(&"checkpoint", box_at())
	Achievements.add("pet_parties")


func _player(slot: int) -> MapPlayer:
	for p: MapPlayer in world.players:
		if p.slot == slot:
			return p
	return null


## Grab at the Pet Box (WorldMap._activate).
func open_box(slot: int) -> void:
	if not world._own.is_open(slot):
		world._own.open(BoxMenu.new(world, slot))


# --- How they look (presentation only) ------------------------------------------------------

var _views := {}            # variant -> MapFollowers.Sprout
var _balls := {}            # variant -> MeshInstance3D
var _signs: Array[Label3D] = []
var _sort_t := 0.0
var _clock := 0.0
var _near: Array = []       # the variants shown, nearest first
var _told := false
var _dance := 0.0


func _show(v: int, big: bool) -> void:
	var s: MapFollowers.Sprout = _views.get(v)
	if s == null:
		return
	if big:
		s.show_off()
	else:
		s.cuddled()
	s.confetti(10 if big else 6)


func _make_signs() -> void:
	for h in homes:
		var l := MapBuilder.label(world, (h.at as Vector3) + Vector3(0, ground_y_at(h.at) + 3.4, 0), "", 46)
		l.visibility_range_end = 70.0
		_signs.append(l)


## (before the visitors are there to ask: a cell's own top)
func ground_y_at(p: Vector3) -> float:
	return map.cell_top(map.cell_of(p)).y


func _write_signs() -> void:
	for i in homes.size():
		var met := 0
		for v: int in homes[i].pets:
			met += int(owners().any(func(s: int) -> bool: return Session.pets_of(s).has(v)))
		var words := "%s\n%d of %d met" % [homes[i].name, met, (homes[i].pets as Array).size()]
		if (homes[i].pets as Array).any(func(v: int) -> bool: return wild.has(v)):
			words += "\nA wild pet is visiting!"
		if _signs[i].text != words:
			_signs[i].text = words


## Who's looking: this machine's own players (everyone, when there's only bots).
func _watchers() -> Array:
	var mine: Array = world.players.filter(func(p: MapPlayer) -> bool: return world._mini.is_local(p.slot) and not BotBrain.is_bot(int(world._devices.get(p.slot, 0))))
	return mine if not mine.is_empty() else world.players


func present(delta: float) -> void:
	if homes.is_empty() or world._own == null:
		return
	_clock += delta
	_sort_t -= delta
	var eyes := _watchers()
	if _sort_t <= 0.0 and not eyes.is_empty():
		_sort_t = 0.4
		_sort(eyes)
	if not _told and world.hud != null:
		_told = true
		world.hud.flash("Every pet you've met lives here. Walk up to one, look at it and hold Grab!", 6.0, Hud.pet_icon(here[0]) if not here.is_empty() else null, Hud.GOOD)
	var made := 0
	for i in _near.size():
		var v: int = _near[i]
		var s: MapFollowers.Sprout = _views.get(v)
		if s == null:
			if made > 0:
				continue  # (one a frame: nobody feels it)
			made += 1
			s = MapFollowers.Sprout.new(v)
			world.add_child(s)
			_views[v] = s
			s.global_position = at(v)
			s.grow(_stage(v))
		_pose(v, s, delta)
	_party_looks(delta)
	_talk(eyes, delta)


func _stage(v: int) -> int:
	var best := 0
	for s in home_with(v):
		best = maxi(best, PetGrowth.stage_of(s, v))
	return best


func _sort(eyes: Array) -> void:
	_write_signs()
	var phone := Session.phone_web()
	var by: Array = []
	for v in here:
		var spot := at(v)
		var d := INF
		for p: MapPlayer in eyes:
			d = minf(d, MapVisitors._flat(p.global_position, spot))
		if d < FAR:
			by.append([d, v])
	by.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and a[1] < b[1])
	by.resize(mini(by.size(), SHOWN_PHONE if phone else SHOWN))
	_near = by.map(func(a: Array) -> int: return a[1])
	var most := MODELS_PHONE if phone else MODELS
	var on := Styles.models("pets")
	var fresh := 0
	for v: int in _views.keys():
		var s: MapFollowers.Sprout = _views[v]
		var i := _near.find(v)
		if i >= 0 and not s.visible:
			s.global_position = at(v)
		s.visible = i >= 0
		if i < 0:
			s.use_model(false)
			if not here.has(v):
				Vfx.spawn("poof", s.global_position + Vector3(0, 0.4, 0))
				s.queue_free()
				_views.erase(v)
				_drop_ball(v)
			continue
		s.grow(_stage(v))
		var d: float = by[i][0]
		if s.model != null and (not on or i >= most + 4 or d > MODEL_FAR + 3.0):
			s.use_model(false)
		elif s.model == null and on and i < most and d < MODEL_FAR and fresh < 2:
			fresh += 1
			s.use_model(true)


func _pose(v: int, s: MapFollowers.Sprout, delta: float) -> void:
	var goal := at(v)
	var c := map.cell_of(s.global_position)
	var wet := map.is_pool(c.x, c.y)
	s.swimming = wet and not s.flier
	s.hover = lerpf(s.hover, (1.1 if s.flier else 0.0) + (sin(_clock * 2.6 + v) * 0.1 if s.flier else 0.0), 1.0 - exp(-5.0 * delta))
	s.pace = 3.0
	s.follow(goal, delta)
	var y := ground_y(s.global_position)
	if s.swimming:
		y += sin(_clock * 2.4 + v) * MapFollowers.BOB - MapFollowers.FLOAT_SINK
	s.global_position.y = lerpf(s.global_position.y, y, 1.0 - exp(-14.0 * delta))
	var hi := int(pets[v].hi)
	if hi >= 0 and (pets[v].play as Dictionary).is_empty():  # (up at whoever's come to see it)
		var p := _player(hi)
		if p != null:
			var to := p.global_position - s.global_position
			if s.model != null:
				s.model.face(Vector3(to.x, 0, to.z), delta)
			elif absf(to.x) > 0.2:
				s.sprite.flip_h = to.x < 0.0
	_nuzzle(v, s, delta)
	_ball(v, s)


var _nuzzles := {}          # variant -> how many of this cuddle's three it's had

## A cuddle, close up to its friend: face to face, and three times a nuzzle, a hop and hearts.
func _nuzzle(v: int, s: MapFollowers.Sprout, delta: float) -> void:
	var play: Dictionary = pets[v].play
	if not play.has("cuddle"):
		_nuzzles.erase(v)
		return
	var p := _player(int(play.by))
	if p == null:
		return
	var to := p.global_position - s.global_position
	if s.model != null:
		s.model.face(Vector3(to.x, 0, to.z), delta)
	elif absf(to.x) > 0.1:
		s.sprite.flip_h = to.x < 0.0
	var n := clampi(int((float(play.t) - 0.45) / 0.55) + 1, 0, 3) if float(play.t) > 0.45 else 0
	if n <= int(_nuzzles.get(v, 0)):
		return
	_nuzzles[v] = n
	Vfx.spawn("hearts", s.global_position + Vector3(0, 0.9 + s.hover, 0))
	Sfx.play(&"pop", s.global_position, 1.1 + 0.15 * n)
	_show(v, n == 3)


func _drop_ball(v: int) -> void:
	if _balls.has(v):
		_balls[v].queue_free()
		_balls.erase(v)


## The ball: thrown, bouncing where it lands, then home in its mouth.
func _ball(v: int, s: MapFollowers.Sprout) -> void:
	var play: Dictionary = pets[v].play
	if play.is_empty() or play.has("cuddle"):
		_drop_ball(v)
		return
	if not _balls.has(v):
		var m := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.24
		ball.height = 0.48
		ball.radial_segments = 20
		ball.rings = 10
		m.mesh = ball
		m.material_override = BossModel.material(Color("#ff5a4a"), false, false, BossModel.Tone.NORMAL, {"accent": Color("#fff2d8"), "pattern": 4, "cell": 2.0})
		world.add_child(m)
		_balls[v] = m
	var b: MeshInstance3D = _balls[v]
	var f := float(play.t)
	var to: Vector3 = play.to
	to.y = ground_y(to) + 0.24
	if f < 1.25:
		var u := clampf(f / 0.8, 0.0, 1.0)
		b.global_position = (play.from as Vector3).lerp(to, u) + Vector3(0, sin(u * PI) * 2.2 if u < 1.0 else absf(sin((f - 0.8) * 7.0)) * 0.35, 0)
		b.rotation = Vector3(f * 9.0, f * 4.0, 0)
	else:
		b.global_position = s.global_position + Vector3(0, 0.95 + s.sprite.position.y, 0)


func _party_looks(delta: float) -> void:
	if party <= PARTY_WALK or party > PARTY - PARTY_WALK or _near.is_empty():
		return
	_dance -= delta
	if _dance > 0.0:
		return
	_dance = 0.24
	for k in 3:
		var v: int = _near[randi() % _near.size()]
		var s: MapFollowers.Sprout = _views.get(v)
		if s != null:
			if k == 0 and s.stage >= PetGrowth.Stage.KID:
				s.show_off()
			else:
				s.hop_once()
			if k == 1:
				s.confetti(8)


const PLATE_NEAR := 5.0      # a pet's nameplate shows this near...
const PLATE_MOST := 4        # ...the nearest few of them...
const PLATE_APART := 1.5     # ...never one over another

## The nameplates of the pets by each of this machine's players, fading in and out; the one they look at has the ring that
## holding Grab fills.
func _talk(eyes: Array, delta: float) -> void:
	for v: int in _plates:
		_plates[v].near = false
	for p: MapPlayer in eyes:
		if world._own.is_open(p.slot):
			continue
		var by: Array = []
		for u: int in _near:
			var s: MapFollowers.Sprout = _views.get(u)
			if s != null and (pets[u].play as Dictionary).is_empty():
				var d := MapVisitors._flat(p.global_position, s.global_position)
				if d < PLATE_NEAR:
					by.append([d if int(pets[u].hi) != p.slot else -1.0, u])  # (the one looking back at you comes first)
		by.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var got: Array[Vector3] = []
		for b: Array in by:
			var s: MapFollowers.Sprout = _views[b[1]]
			if got.size() >= PLATE_MOST or got.any(func(q: Vector3) -> bool: return MapVisitors._flat(q, s.global_position) < PLATE_APART):
				continue
			got.append(s.global_position)
			_plate(b[1], p.slot, int(_eye.get(p.slot, -1)) == int(b[1]))
	for v: int in _plates.keys():
		var plate: PetPlate = _plates[v]
		var s: MapFollowers.Sprout = _views.get(v)
		if s != null:
			plate.global_position = s.global_position + Vector3(0, PLATE_UP + s.hover, 0)
		plate.fade(delta if s != null else 1.0)
		if not plate.near and not plate.visible:
			plate.queue_free()
			_plates.erase(v)


## What their Grab button is called ("F", "RB").
func _grab_key(slot: int) -> String:
	var device := int(world._devices.get(slot, InputHub.KB_A))
	var b := Bindings.hint_bind(device, "grab", false)
	return Bindings.bind_name(device, b) if b >= 0 else "Grab"


const PLATE_UP := 1.3
var _plates := {}           # variant -> PetPlate


func _plate(v: int, slot: int, looked: bool) -> void:
	var plate: PetPlate = _plates.get(v)
	if plate == null:
		plate = PetPlate.new()
		world.add_child(plate)
		_plates[v] = plate
	plate.near = true
	var whose := home_with(v)
	var hint := _grab_key(slot) if looked else ""
	plate.ring = clampf(float(_hold[slot][1]) / HOLD, 0.0, 1.0) if looked and _hold.has(slot) else 0.0
	if whose.has(slot):
		var l := PetGrowth.level_of(slot, v)
		var at_ := PetGrowth.progress(slot, v)
		plate.say(Followers.NAMES[v], "%s   Lv %d" % [PetGrowth.STAGE_NAMES[PetGrowth.stage_at(l)], l],
			PetGrowth.STAGE_COLOURS[PetGrowth.stage_at(l)], 1.0 if l >= PetGrowth.MAX_LEVEL else float(at_.x) / maxi(at_.y, 1), hint)
	elif is_wild(v, slot):
		plate.say(Followers.NAMES[v], "Wild", PetCard.COME, 0.0, hint)
	else:
		plate.say(Followers.NAMES[v], "%s's pet" % Session.tag_of(whose[0]) if not whose.is_empty() else "", Color("#a8b4d8"), 0.0, hint)


# --- The menus -----------------------------------------------------------------------------------

## One pet, and what you can do together.
class PetMenu extends MapMenu:
	var v := 0
	var _inv: MapMenus.Inventory  # (the Pets tab's own ways of bringing one along, treats and buddies)

	func _init(p_map, p_slot: int, p_v: int) -> void:
		super(p_map, p_slot)
		v = p_v
		_inv = MapMenus.Inventory.new(p_map, p_slot)
		_inv.tab = MapMenus.Inventory.Tab.PETS
		_inv.sel = v

	func mine() -> bool:
		return (map.sanctuary as PetSanctuary).home_with(v).has(slot)

	func rows() -> Array[String]:
		var out: Array[String] = ["cuddle", "fetch"]
		if mine():
			out.append_array(["treat", "bring", "buddy"])
		elif (map.sanctuary as PetSanctuary).is_wild(v, slot):
			out.push_front("friend")
		out.append("bye")
		return out

	func _full() -> bool:
		return _inv.following().size() >= Followers.MAX_PER_PLAYER

	## Who'd go home to make room: the last in line.
	func _last() -> int:
		return int(_inv.following()[-1]) if not _inv.following().is_empty() else -1

	func _words(row: String) -> String:
		match row:
			"friend": return "Give a treat, make friends!" if PetGrowth.treats_of(slot) > 0 else "Make friends: bring a treat"
			"cuddle": return "Cuddle"
			"fetch": return "Play fetch"
			"treat": return "Give a treat  (you have %d)" % PetGrowth.treats_of(slot)
			"bring": return "Come along with me!" if not _full() else "Swap with %s" % _inv.pet_name(_last())
			"buddy": return "Be my buddy!"
		return "Bye for now"

	func title() -> String:
		return Followers.NAMES[v]

	func _head() -> Array:
		if (map.sanctuary as PetSanctuary).is_wild(v, slot):
			return ["A wild pet, just visiting", ""]
		if not mine():
			var whose := (map.sanctuary as PetSanctuary).home_with(v)
			return ["%s's pet" % Session.tag_of(whose[0]) if not whose.is_empty() else "Out with a friend", ""]
		var l := PetGrowth.level_of(slot, v)
		var p := PetGrowth.progress(slot, v)
		var kind := PetGrowth.perk_kind(v)
		var out := ["%s, level %d" % [PetGrowth.STAGE_NAMES[PetGrowth.stage_of(slot, v)], l] + ("   %d / %d XP" % [p.x, p.y] if l < PetGrowth.MAX_LEVEL else "")]
		if PetGrowth.next_words(l) != "":
			out.append(PetGrowth.next_words(l))
		out.append("%s: %s" % [PetGrowth.POWER_NAMES[kind], PetGrowth.power_size(kind, PetGrowth.stage_of(slot, v) + 1)])
		out.append("")
		return out

	func lines() -> Array:
		return _head() + rows().map(_words)

	func selected() -> int:
		return _head().size() + sel

	func make_view() -> Control:
		return PetMenuView.new(self, map)

	func pet() -> int:
		return v

	func facts() -> String:
		return "" if mine() else str(_head()[0])

	## What the view shows for each row (PetMenuView).
	func actions() -> Array:
		var full_up := PetGrowth.treats_of(slot) <= 0 or PetGrowth.level_of(slot, v) >= PetGrowth.MAX_LEVEL
		return rows().map(func(r: String) -> Dictionary:
			match r:
				"friend": return {icon = "treat", words = "Make friends  x1" if PetGrowth.treats_of(slot) > 0 else "Needs a treat", colour = PetCard.TREAT, dim = PetGrowth.treats_of(slot) <= 0}
				"cuddle": return {icon = "heart", words = "Cuddle", colour = PetCard.CUDDLE}
				"fetch": return {icon = "ball", words = "Play fetch", colour = PetCard.FETCH}
				"treat": return {icon = "treat", words = "Treat  x%d" % PetGrowth.treats_of(slot), colour = PetCard.TREAT, dim = full_up}
				"bring": return {icon = "paw", words = _words(r), colour = PetCard.COME}
				"buddy": return {icon = "star", words = "Make buddy", colour = PetCard.BUDDY}
			return {icon = "wave", words = _words(r), colour = PetCard.BYE})

	func step(f: InputFrame) -> bool:
		var r := rows()
		sel = clampi(sel, 0, r.size() - 1)
		var d := _vertical(f)
		if d != 0:
			sel = wrapi(sel + d, 0, r.size())
			MapMenus.sfx(&"ui_move")
		if _back(f):
			MapMenus.sfx(&"ui_back")
			return true
		if not _confirm(f):
			return false
		var home: PetSanctuary = map.sanctuary
		match r[sel]:
			"friend":
				MapMenus.sfx(&"pop" if home.befriend(slot, v) else &"ui_back")
				sel = 0
				return false
			"cuddle":
				home.cuddle(slot, v)  # (the menu goes away first: nothing in front of it)
				return true
			"fetch":
				home.throw_ball(slot, v)
				return true
			"treat":
				_inv.give_treat()
				return false
			"bring", "buddy":
				var buddy: bool = r[sel] == "buddy"
				if _full():
					var out_ := _last()
					_inv.sel = out_
					_inv._toggle_pet(out_)
					_inv.sel = v
				if buddy:
					_inv.make_buddy()
				else:
					_inv._toggle_pet(v)
					MapMenus._toast(map, "%s comes along with %s" % [Followers.NAMES[v], Session.tag_of(slot)], slot, true)
				home._count()
				return true
		MapMenus.sfx(&"ui_back")
		return true


## The Pet Box: the line you take with you, and the bell.
class BoxMenu extends MapMenu:
	const ROWS: Array[String] = ["Choose who comes with you", "Ring the bell: everyone to the plaza!", "Send them all home", "Bye"]

	func title() -> String:
		return "Pet Box"

	func _head() -> Array:
		var met := Session.pets_of(slot).size()
		return ["%d of %d pets met     %d with you" % [met, Followers.VARIANTS, (Session.parade.get(slot, []) as Array).size()], ""]

	func lines() -> Array:
		return _head() + ROWS

	func selected() -> int:
		return _head().size() + sel

	func make_view() -> Control:
		return PetMenuView.new(self, map)

	func pet() -> int:
		return -1

	func mine() -> bool:
		return false

	func facts() -> String:
		return "%d of %d pets met" % [Session.pets_of(slot).size(), Followers.VARIANTS]

	func actions() -> Array:
		var none := (Session.parade.get(slot, []) as Array).is_empty()
		return [{icon = "paw", words = "Choose who comes", colour = PetCard.COME}, {icon = "bell", words = "Ring for everyone!", colour = PetCard.BUDDY},
			{icon = "home", words = "Send them all home", colour = PetCard.FETCH, dim = none}, {icon = "wave", words = "Bye for now", colour = PetCard.BYE}]

	func step(f: InputFrame) -> bool:
		var d := _vertical(f)
		if d != 0:
			sel = wrapi(sel + d, 0, ROWS.size())
			MapMenus.sfx(&"ui_move")
		if _back(f):
			MapMenus.sfx(&"ui_back")
			return true
		if not _confirm(f):
			return false
		var home: PetSanctuary = map.sanctuary
		var inv := MapMenus.Inventory.new(map, slot)
		inv.tab = MapMenus.Inventory.Tab.PETS
		match sel:
			0:
				home._ask[slot] = inv
			1:
				home.ring()
			2:
				inv.send_all_home()
				home._count()
				return false
		return true
