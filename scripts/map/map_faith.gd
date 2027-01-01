class_name MapFaith extends Node3D

## Light against darkness on the islands: the story's first pieces, real life in a game - Jesus is love, light
## and peace; the devil is darkness, destruction and lies.
##
##   Chapel ........... one on every island: a sanctuary (no harm comes to you inside it, no enemy comes in).
##                      Stand still in it a moment to pray: you carry the Light of the World (a lantern) for a
##                      while, and a burdened heart repents there.
##   Shadows .......... dark things that whisper lies. Nothing you hit them with hurts them; the light does
##                      (a lantern near them, or the Sword of the Spirit's spin). They can't touch whoever
##                      carries the light, and they flee from it.
##   Verse scrolls .... six on every island, each with its verse, gathered in the Book (pause: Book). Two more are
##                      hidden in every level (the "scroll" entity).
##   Fruit of the Spirit  nine fruits (Galatians 5:22-23), one on each island and two on the first; picked with a
##                      friend near, both get coins.
##   Armor of God ..... six pieces (Ephesians 6), one on six islands, worn by the whole team from then on:
##                      belt (the Deceiver's lies show), breastplate (a hit blocked now and then), shoes (a little
##                      faster), shield (fire can't hurt you), helmet (one save from being knocked out each
##                      island), sword (a spin drives shadows away, and hits the Deceiver twice as hard).
##   The Deceiver ..... a serpent in the desert (Sunscorch) who fights with lies: copies of himself, fake gold.
##                      By his lair, his chest: "I will give it all to you". Beaten, the darkness there lifts.
##   Deeds ............ every player's light and dark deeds are kept (the story's end judges them). A dark deed
##                      leaves a burden: no levels, pipes or fast travel until you've repented at a chapel and
##                      done something good (rescued a friend, found a scroll, driven away a shadow).
##   Sins ............. what's a sin in real life is a dark deed here too: greed (the Deceiver's gold), stealing
##                      (a market stall's fruit not paid for at its honesty box), hurting others (throwing a friend
##                      into harm), cruelty (throwing a pet into the sea), neglect (leaving a friend in their
##                      bubble with no help), and unkind words in chat (Sins).
##   Nativity ......... in Christmas time (1 December - 6 January), a stable with the newborn King on World 1.
##
## Everything that changes the game is in tick(), deterministic and in state_values() (lockstep safe); the
## progress is Session.faith, the host's online. Models, glows and whispers are presentation (_process).

const CHAPEL_R := 2.6          # the sanctuary's reach round the chapel's middle
const PRAY_TIME := 1.5         # standing still this long in it: a prayer
const LIGHT_TIME := 60.0       # how long a prayer's light lasts
const LIGHT_R := 3.6           # the light's reach (shadows fade in it; decoys vanish)
const SHADOW_SEE := 9.0
const SHADOW_SPEED := 1.5
const SHADOW_FLEE := 2.3
const SHADOW_FADE := 1.1       # seconds in the light before a shadow's gone
const SHADOW_HOVER := 0.7
const PICK_R := 0.95
const SPACING := 7             # cells between the things placed on an island
const BREAST_CD := 30.0
const DECEIVER_HP := 6
const DECEIVER_WAKE := 11.0
const DECEIVER_ORBIT := 3.0
const DECEIVER_CYCLE := 6.0
const DECEIVER_REACH := 0.8
const CHEST_COINS := 300
const STOMP_BOUNCE := 8.5
const DESERT := "res://maps/sunscorch_desert.json"
const FRUIT_PRICE := 10        # a market stall's fruit, paid at its honesty box (Grab)
const THROWN_BLAME := 150      # ticks after a throw that harm still counts as the thrower's doing
const NEGLECT_TIME := 20.0     # a friend in a bubble this long with you near and no help: neglect
const HOLD_TIME := 1.0         # a verse found or a sin done: the island holds still this long (and it's read aloud)
const KNEEL_AFTER := 0.25      # standing still in a chapel this long: down on their knees

const FRUITS: Array[Array] = [  # [the fruit's virtue, its colour, its shape: 0 round, 1 long, 2 bunch]
	["Love", Color(0.9, 0.15, 0.2), 0], ["Joy", Color(1.0, 0.6, 0.1), 0], ["Peace", Color(0.55, 0.3, 0.75), 2],
	["Patience", Color(0.6, 0.8, 0.25), 1], ["Kindness", Color(1.0, 0.7, 0.55), 0], ["Goodness", Color(0.45, 0.2, 0.45), 0],
	["Faithfulness", Color(1.0, 0.9, 0.25), 1], ["Gentleness", Color(0.85, 0.05, 0.2), 2], ["Self-control", Color(0.75, 0.1, 0.25), 0],
]
const FRUIT_VERSE := ["But the Holy Spirit produces this kind of fruit in our lives: love, joy, peace, patience, kindness, goodness, faithfulness, gentleness, and self-control.", "Galatians 5:22-23"]
const ARMOR: Array[Array] = [  # [name, what it does]
	["Belt of Truth", "the Deceiver's lies show for what they are"],
	["Breastplate of Righteousness", "a hit blocked every %d seconds" % int(BREAST_CD)],
	["Shoes of Peace", "a little faster on your feet"],
	["Shield of Faith", "fire can't hurt you"],
	["Helmet of Salvation", "one save from being knocked out on each island"],
	["Sword of the Spirit", "a spin drives shadows away and hits the Deceiver twice as hard"],
]
const ARMOR_VERSE := ["Put on all of God's armor so that you will be able to stand firm against all strategies of the devil.", "Ephesians 6:11"]
const LIES: Array[String] = [
	"You're not good enough.", "Nobody cares about you.", "God could never forgive you.", "You're on your own.",
	"Just one more hour won't hurt.", "It doesn't matter what you do.", "Nobody will ever know.", "Give up.",
	"You have to earn love.", "Take it - you deserve it.",
]
const TRUTHS: Array[String] = [
	"You are loved.", "You are forgiven.", "You are never alone.", "God made you on purpose.",
	"The light always wins.", "Jesus is with you.",
]
const FORGIVEN := ["But if we confess our sins to him, he is faithful and just to forgive us our sins and to cleanse us from all wickedness.", "1 John 1:9"]
const TEMPTED := ["I will give it all to you, if you will kneel down and worship me.", "Matthew 4:9"]
const ANSWER := ["You must worship the LORD your God and serve only him.", "Matthew 4:10"]
const BORN := ["The Savior - yes, the Messiah, the Lord - has been born today in Bethlehem, the city of David!", "Luke 2:11"]

## The whole team's armor (Session.faith): set as an island is built, read by the sim's hooks (MapPlayer, MapEnemies).
static var shield_on := false
var _night_was := false  # (the shadows' last tick was in the night: nightfall brings them back)
static var current: MapFaith = null

var world: Node
var map: MapData
var island := -1
var chapel := Vector3.INF
var shadows: Array[Dictionary] = []      # {at, home, alive, fade}
var pickups: Array[Dictionary] = []      # {kind: scroll / fruit / armor, n, at, taken}
var light_t: Dictionary = {}             # slot -> seconds of light left
var pray_t: Dictionary = {}              # slot -> seconds standing still in the chapel
var prayed: Dictionary = {}              # slot -> true: prayed this stay (leaving the chapel re-arms it)
var breast_cd: Dictionary = {}           # slot -> seconds before the breastplate blocks again
var helmet_used: Dictionary = {}         # slot -> true: the helmet's save is spent on this island
var dec := {}                            # the Deceiver: {lair, at, hp, t, hurt_t, awake, cycle, decoys, fakes}
var chest := {}                          # his chest: {at, open}
var stall := {}                          # the market stall: {at, box, fruit: [Vector3 or null], paid: {slot: n}}
var thrown_by: Dictionary = {}           # slot thrown -> [thrower's slot, the tick]
var bubble_t: Dictionary = {}            # slot -> seconds in a bubble with a friend near
var hold := 0.0                          # seconds the island still holds still (WorldMap._tick: a verse, a sin)
var judgment: MapJudgment = null         # World 1: the Great White Throne (the story's end)
## Offline, a sin from chat waits here for the next tick (online it's a lockstep event: sin_event).
static var pending: Array = []
# presentation
var _nodes: Dictionary = {}              # what each sim thing is drawn with
var _lamps: Dictionary = {}              # slot -> the light round a player who carries it
var _auras: Dictionary = {}              # slot -> their soul's aura: light, or dark
var _t := 0.0


func _init(p_world: Node, p_map: MapData) -> void:
	world = p_world
	map = p_map
	name = "Faith"
	island = MapScreen.LAYOUT.keys().find(map.path)
	current = self
	shield_on = Session.faith_armor(3)
	MapPlayer.faith_speed = Tuning.FAITH_SHOES if Session.faith_armor(2) else 1.0


## Only on the islands (not a level's 3D part, not a party game).
static func wanted(w: Node, m: MapData) -> bool:
	return MapScreen.LAYOUT.has(m.path) and m.path != MapScreen.SANCTUARY and not bool(w.call(&"in_section")) and w.get("game") == null


func _ready() -> void:
	_place()


func _exit_tree() -> void:
	if current == self:
		current = null
		shield_on = false
		MapPlayer.faith_speed = 1.0


# ============================================================================
# Placing (the same on every machine: by the island's own cells)
# ============================================================================

func _place() -> void:
	var cells := _free_cells()
	var spots: Array[Vector2i] = []
	var take := func(gap := SPACING) -> Vector2i:
		for c: Vector2i in cells:
			var ok := true
			for s in spots:
				if absi(s.x - c.x) + absi(s.y - c.y) < gap:
					ok = false
					break
			if ok:
				spots.append(c)
				return c
		return Vector2i(-1, -1)
	# a find needs less room than a building: with no wide clearing left (World 1's full), a small one does
	var small: Array = []
	var find := func() -> Vector2i:
		var at: Vector2i = take.call()
		if at.x >= 0:
			return at
		if small.is_empty():
			small.append_array(_free_cells(3))
		for gap in [SPACING, 4]:
			for q: Vector2i in small:
				if spots.all(func(s: Vector2i) -> bool: return absi(s.x - q.x) + absi(s.y - q.y) >= gap):
					spots.append(q)
					return q
		return at
	var c: Vector2i = take.call()
	if c.x >= 0:
		chapel = map.cell_top(c)
		_chapel_model(chapel)
	if island == 0:  # the Great White Throne, home on World 1 (its gate opens at the story's end): next, so it has its room
		c = take.call()
		if c.x >= 0:
			judgment = MapJudgment.new(self, map.cell_top(c))
			add_child(judgment)
	if map.path == DESERT and not Session.faith_flag("deceiver"):
		c = take.call()
		if c.x >= 0:
			var lair := map.cell_top(c)
			dec = {lair = lair, at = lair + Vector3(DECEIVER_ORBIT, 0, 0), hp = DECEIVER_HP, t = 0.0, hurt_t = 0.0,
				awake = false, cycle = -1, decoys = [], fakes = [], spin = 0.0}
			_deceiver_model()
			if not Session.faith_flag("chest"):
				var cc: Vector2i = take.call()
				if cc.x >= 0:
					chest = {at = map.cell_top(cc), open = false}
					_chest_model()
	for k in 3:
		c = find.call()
		if c.x >= 0 and not Session.faith_scroll(map.path, k):
			_add_pickup("scroll", isle_scroll(island, k), map.cell_top(c), k)
	for f in ([island, 8] if island == 0 else [island]):
		c = find.call()
		if c.x >= 0 and f < FRUITS.size() and not Session.faith_bit("fruit", f):
			_add_pickup("fruit", f, map.cell_top(c))
	if island >= 1 and island <= ARMOR.size():
		c = find.call()
		if c.x >= 0 and not Session.faith_armor(island - 1):
			_add_pickup("armor", island - 1, map.cell_top(c))
	var n_shadows := 2 if island == 0 else 3 + island / 2
	if map.path == DESERT:
		n_shadows = 0 if Session.faith_flag("deceiver") else 6
	if not Session.experimental():
		n_shadows = 0  # (only the light from praying drives them off: the experimental update's)
	for i in n_shadows:
		c = take.call(4)  # (shadows may wander closer together)
		if c.x < 0:
			break
		var at := map.cell_top(c) + Vector3.UP * SHADOW_HOVER
		shadows.append({at = at, home = at, alive = true, fade = 0.0})
		_shadow_model(shadows.size() - 1)
	c = take.call(4)
	if c.x >= 0:
		var at := map.cell_top(c)
		stall = {at = at, box = at + Vector3(1.1, 0, 0), fruit = [], paid = {}}
		for k in 3:
			(stall.fruit as Array).append(at + Vector3(-0.45 + 0.45 * float(k), 1.15, 0.0))
		_stall_model()
	for k in range(3, Session.ISLE_SCROLLS):  # (after all the rest: nothing that was there before moves for them)
		c = find.call()
		if c.x >= 0 and not Session.faith_scroll(map.path, k):
			_add_pickup("scroll", isle_scroll(island, k), map.cell_top(c), k)
	if island == 0 and christmas():  # (last: nothing else's spot depends on the date)
		c = take.call()
		if c.x >= 0:
			_nativity(map.cell_top(c))


## Christmas time on this machine's calendar (the nativity is only scenery: no harm if two machines disagree).
static func christmas() -> bool:
	var d := Time.get_date_dict_from_system()
	return int(d.month) == 12 or (int(d.month) == 1 and int(d.day) <= 6)


## Level, dry, empty land, away from everything already there, in an order of its own (each island's differs): the middles
## of clearings `wide` cells across.
func _free_cells(wide := 5) -> Array[Vector2i]:
	var half := wide / 2
	var used := {}
	for p: Dictionary in map.props + map.entity_props():
		used[map.node_cell(p)] = true
	for n: Dictionary in map.nodes:
		used[map.node_cell(n)] = true
	for e: Dictionary in map.entities:
		used[map.node_cell(e)] = true
	var hill := MapBuilder.hilltop(map)
	# (free: land, with nothing on any of the `wide` x `wide` cells round it. How far each run of such cells reaches along its row
	# up to each cell, then how many rows down it's that wide: every cell looked at once, not over and over)
	var w := map.width
	var run := PackedInt32Array()
	run.resize(w * map.depth)
	for z in map.depth:
		var n := 0
		for x in w:
			n = 0 if used.has(Vector2i(x, z)) or not map.has_land(x, z) else n + 1
			run[z * w + x] = n
	var rows := PackedInt32Array()
	rows.resize(w)
	var order := PackedInt64Array()  # (each free cell's hash, then its place: sorted in one go)
	var key := map.path
	for low in map.depth:  # (the clearing's lowest row)
		for x in range(half, w - half):
			rows[x] = rows[x] + 1 if run[low * w + x + half] >= wide else 0
			if rows[x] < wide:
				continue
			var z := low - half
			if absi(x - hill.x) <= 3 and absi(z - hill.y) <= 3:
				continue
			var k := map.corners(x, z)
			if maxf(maxf(k[0], k[1]), maxf(k[2], k[3])) - minf(minf(k[0], k[1]), minf(k[2], k[3])) > 0.4:
				continue
			order.append((hash("%s|%d|%d" % [key, x, z]) << 24) | (z * w + x))
	order.sort()
	var out: Array[Vector2i] = []
	for o in order:
		var i := o & 0xffffff
		out.append(Vector2i(i % w, i / w))
	return out


func _add_pickup(kind: String, n: int, at: Vector3, k := 0) -> void:
	pickups.append({kind = kind, n = n, at = at + Vector3.UP * 0.9, taken = false, k = k})
	_pickup_model(pickups.size() - 1)


# ============================================================================
# The sim
# ============================================================================

func tick(dt: float) -> void:
	var lit: Array[MapPlayer] = []
	for p: MapPlayer in world.players:
		if p.out or p.bubble:
			continue
		if float(light_t.get(p.slot, 0.0)) > 0.0:
			light_t[p.slot] = maxf(float(light_t[p.slot]) - dt, 0.0)
			lit.append(p)
		if float(breast_cd.get(p.slot, 0.0)) > 0.0:
			breast_cd[p.slot] = maxf(float(breast_cd[p.slot]) - dt, 0.0)
	_chapel_tick(dt)
	_shadows_tick(dt, lit)
	_pickups_tick()
	if not dec.is_empty():
		_deceiver_tick(dt, lit)
	if not chest.is_empty() and not bool(chest.open):
		_chest_tick()
	if not stall.is_empty():
		_stall_tick()
	_neglect_tick(dt)
	if judgment != null:
		judgment.tick(dt)
	for ev in pending:
		if bool(ev.get("light", false)):
			MapFaith.sin_event(world, int(ev.slot), str(ev.why), true)
		else:
			_dark(int(ev.slot), str(ev.why))
	pending.clear()


func _chapel_tick(dt: float) -> void:
	if chapel == Vector3.INF or not Session.experimental():
		return  # (praying at a chapel: the experimental update's; the chapel's still a sanctuary)
	for p: MapPlayer in world.players:
		if p.out or p.bubble:
			continue
		if not in_chapel(p.global_position):
			pray_t.erase(p.slot)
			prayed.erase(p.slot)
			p.praying = false
			continue
		var flat := Vector2(p.velocity.x, p.velocity.z).length()
		if flat > 0.6 or not p.grounded():
			pray_t[p.slot] = 0.0
			p.praying = false
			continue
		pray_t[p.slot] = float(pray_t.get(p.slot, 0.0)) + dt
		p.praying = float(pray_t[p.slot]) >= KNEEL_AFTER  # (on their knees, hands together, facing the altar)
		p.pray_yaw = PI * 0.5  # (the altar's at the chapel's -z)
		if float(pray_t[p.slot]) >= PRAY_TIME and not prayed.has(p.slot):
			prayed[p.slot] = true
			light_t[p.slot] = LIGHT_TIME
			Sfx.play(&"secret", p.global_position, 1.2)
			Vfx.spawn("sparkle", p.global_position + Vector3.UP, -1, {scale = 1.4})
			if Session.faith_burdened(p.slot):
				Session.faith_repent(p.slot)
				_flash_burden(p.slot)
			else:
				var v: Array = Scripture.VERSES[posmod(int(world.tick) + p.slot * 7, Scripture.VERSES.size())]
				_say("%s prayed - the Light of the World is with you!\n%s" % [Session.tag_of(p.slot), Scripture.line(v)], 4.0)


func in_chapel(at: Vector3) -> bool:
	return chapel != Vector3.INF and Vector2(at.x - chapel.x, at.z - chapel.z).length() < CHAPEL_R \
		and absf(at.y - chapel.y) < 2.5


func _shadows_tick(dt: float, lit: Array[MapPlayer]) -> void:
	var sword := Session.faith_armor(5)
	var night := Session.is_night()
	if night and not _night_was:  # (nightfall: the shadows driven off come back, bolder - carry the light)
		for s: Dictionary in shadows:
			if not bool(s.alive):
				s.alive = true
				s.at = s.home
				s.fade = 0.0
		if not shadows.is_empty():
			_say("Night falls, and the shadows come out. Pray at the chapel to carry the Light.\n\"The light shines in the darkness, and the darkness can never extinguish it.\" - John 1:5", 4.0)
	_night_was = night
	var see := SHADOW_SEE * (1.5 if night else 1.0)
	var bold := 1.25 if night else 1.0
	for i in shadows.size():
		var s: Dictionary = shadows[i]
		if not bool(s.alive):
			continue
		var at: Vector3 = s.at
		# the light: it fades in it, and the Sword of the Spirit's spin drives it off at once
		var in_light: MapPlayer = null
		for p in lit:
			if _flat(p.global_position, at) < LIGHT_R:
				in_light = p
				break
		var struck: MapPlayer = null
		if sword:
			for p: MapPlayer in world.players:
				if p.spin_t > Tuning.SPIN_TIME - MapEnemies.SPIN_HIT_TIME and _flat(p.global_position, at) < MapEnemies.SPIN_BOX + 0.4 \
						and absf(p.global_position.y - at.y) < 1.6:
					struck = p
					break
		if in_light != null:
			s.fade = float(s.fade) + dt
		else:
			s.fade = maxf(float(s.fade) - dt * 0.5, 0.0)
		if struck != null or float(s.fade) >= SHADOW_FADE:
			_dispel(i, struck if struck != null else in_light)
			continue
		# where it goes: from the light, to the nearest player who hasn't got it, else home
		var target: MapPlayer = null
		var best := see
		for p: MapPlayer in world.players:
			if p.out or p.bubble:
				continue
			var d := _flat(p.global_position, at)
			if d < best:
				best = d
				target = p
		var to := Vector3.ZERO
		var speed := SHADOW_SPEED * bold
		if target != null and float(light_t.get(target.slot, 0.0)) > 0.0:
			to = at - target.global_position
			speed = SHADOW_FLEE
		elif target != null:
			to = target.global_position - at
		else:
			to = (s.home as Vector3) - at
			speed = SHADOW_SPEED * 0.6
			if Vector2(to.x, to.z).length() < 0.2:
				to = Vector3.ZERO
		to.y = 0.0
		if to.length_squared() > 0.0001:
			var next: Vector3 = at + to.normalized() * speed * dt
			var c := map.cell_of(next)
			if map.has_land(c.x, c.y) and not in_chapel(next):  # (never over the sea, never into a sanctuary)
				next.y = map.cell_top(c).y + SHADOW_HOVER
				s.at = at.lerp(next, 1.0) if absf(next.y - at.y) < 1.6 else at
		# a touch hurts whoever doesn't carry the light
		for p: MapPlayer in world.players:
			if p.out or p.bubble or float(light_t.get(p.slot, 0.0)) > 0.0:
				continue
			if _flat(p.global_position, s.at) < 0.7 and absf(p.global_position.y - (s.at as Vector3).y) < 1.3:
				world.hurt_player(p, s.at)


func _dispel(i: int, by: MapPlayer) -> void:
	var s: Dictionary = shadows[i]
	s.alive = false
	Sfx.play(&"secret", s.at, 1.5)
	Vfx.spawn("sparkle", s.at, -1, {scale = 1.3})
	world.pop_coins(s.at, 3)
	if by != null:
		_light(by.slot)
	var node: Node3D = _nodes.get("shadow%d" % i)
	if node != null:
		node.set_meta(&"truth", TRUTHS[i % TRUTHS.size()])


func _pickups_tick() -> void:
	for i in pickups.size():
		var u: Dictionary = pickups[i]
		if bool(u.taken):
			continue
		for p: MapPlayer in world.players:
			if p.out or p.bubble or p.global_position.distance_to(u.at) > PICK_R + 0.3:
				continue
			u.taken = true
			_take(u, p)
			# held up overhead while they cheer, then into them - as a crown or a seed (CrownGet; their cheer_t: the
			# game holds them still, the same on every machine)
			p.cheer_t = MapPlayer.CHEER_TIME
			var node: Node3D = _nodes.get("pickup%d" % i)
			_nodes.erase("pickup%d" % i)
			if node != null:
				CrownGet.start_item_3d(world, p, node, node.global_position, MapPlayer.CHEER_TIME)
			break


func _take(u: Dictionary, p: MapPlayer) -> void:
	var at: Vector3 = u.at
	Sfx.play(&"medal", at)
	Vfx.spawn("sparkle", at, -1, {scale = 1.4})
	match str(u.kind):
		"scroll":
			Session.faith_add_scroll(map.path, int(u.k))
			var v: Array = scroll_verse(int(u.n))
			var there := scrolls_here()
			_say("A verse scroll!  (%d / %d on this island)\n%s" % [there.x, there.y, Scripture.line(v)], 5.0, false, _aloud(v), Art.icon("scroll"))
			_light(p.slot)
		"fruit":
			var f := int(u.n)
			Session.faith_set_bit("fruit", f)
			var shared := 0
			for q: MapPlayer in world.players:
				if q != p and not q.out and q.global_position.distance_to(at) < 6.0:
					Session.add_coins(q.slot, 25)
					shared += 1
			Session.add_coins(p.slot, 25)
			Session.save_economy()
			_say("Fruit of the Spirit: %s! (%d / 9)%s\n%s" % [FRUITS[f][0], Session.faith_count("fruit", 9),
				"  Shared with a friend: 25 coins each!" if shared > 0 else "", Scripture.line(FRUIT_VERSE)], 5.0,
				false, _aloud(FRUIT_VERSE, "The fruit of the Spirit: %s." % FRUITS[f][0]))
			_light(p.slot)
		"armor":
			var a := int(u.n)
			Session.faith_set_bit("armor", a)
			shield_on = Session.faith_armor(3)
			MapPlayer.faith_speed = Tuning.FAITH_SHOES if Session.faith_armor(2) else 1.0
			_say("The Armor of God: the %s! (%d / 6) - %s.\n%s" % [ARMOR[a][0], Session.faith_count("armor", 6), ARMOR[a][1],
				Scripture.line(ARMOR_VERSE)], 5.0, false, _aloud(ARMOR_VERSE, "The Armor of God: the %s." % ARMOR[a][0]))


## An island's scrolls: found, of how many.
func scrolls_here() -> Vector2i:
	var n := Vector2i(Session.scrolls_in(map.path, Session.ISLE_SCROLLS), 0)
	n.y = n.x
	for u in pickups:
		n.y += int(str(u.kind) == "scroll" and not Session.faith_scroll(map.path, int(u.k)))
	return n


## Which scroll of them all the `k`-th on an island is (the first three of every island came first: theirs keep their verses).
static func isle_scroll(isle: int, k: int) -> int:
	return isle * 3 + k if k < 3 else Session.WORLDS.size() * 3 + isle * 3 + k - 3


## The verse of a level's scroll `n` (1, 2...): the ones no island has first, then the rest.
static func level_verse(level: String, n: int) -> Array:
	var at := Session.LEVELS.find(level)
	var i := posmod((at * Session.LEVEL_SCROLLS if at >= 0 else hash(level) % 1000) + n - 1, Scripture.MORE.size() + Scripture.VERSES.size())
	return Scripture.MORE[i] if i < Scripture.MORE.size() else scroll_verse(i - Scripture.MORE.size() + Session.WORLDS.size() * Session.ISLE_SCROLLS)


## What a verse sounds like read aloud: where it's from, then its words.
static func verse_aloud(v: Array) -> String:
	return "%s. %s" % [v[1], v[0]]


static func scroll_verse(n: int) -> Array:
	return Scripture.VERSES[posmod(n * 5 + 3, Scripture.VERSES.size())]


# --- The Deceiver ----------------------------------------------------------

func _deceiver_tick(dt: float, lit: Array[MapPlayer]) -> void:
	var lair: Vector3 = dec.lair
	if not bool(dec.awake):
		for p: MapPlayer in world.players:
			if not p.out and _flat(p.global_position, lair) < DECEIVER_WAKE:
				dec.awake = true
				Sfx.play(&"secret", lair, 0.6)
				_say("The Deceiver: \"Did God really say...?\"  Don't believe his lies!", 3.0)
				break
		if not bool(dec.awake):
			return
	dec.t = float(dec.t) + dt
	dec.hurt_t = maxf(float(dec.hurt_t) - dt, 0.0)
	var cycle := int(float(dec.t) / DECEIVER_CYCLE)
	var turn: float = float(dec.t) * 0.55 + TAU / 3.0 * float(cycle % 3)  # (each new lie: he's somewhere else on the ring)
	dec.at = lair + Vector3(DetMath.cos(turn), 0, DetMath.sin(turn)) * DECEIVER_ORBIT
	if cycle != int(dec.cycle):  # a new lie: two copies of himself round the ring, and fake gold
		dec.cycle = cycle
		dec.decoys = [1, 2]
		dec.fakes = []
		for k in 3:
			var a := TAU * float(k) / 3.0 + float(cycle) * 0.9
			dec.fakes.append(lair + Vector3(DetMath.cos(a), 0, DetMath.sin(a)) * 1.4 + Vector3.UP * 0.6)
	# his copies: each a third of the ring on from him (the light, or a touch, shows what they are)
	for d in (dec.decoys as Array).duplicate():
		var at := decoy_at(int(d))
		var gone := false
		for p in lit:
			if _flat(p.global_position, at) < LIGHT_R:
				gone = true
		for p: MapPlayer in world.players:
			if gone or p.out or p.bubble:
				continue
			if _flat(p.global_position, at) < DECEIVER_REACH + 0.3 and absf(p.global_position.y - at.y) < 1.8:
				gone = true
				world.hurt_player(p, at)  # (a lie bites whoever believes it)
		if gone:
			(dec.decoys as Array).erase(d)
			Vfx.spawn("sparkle", at + Vector3.UP * 0.6, -1, {scale = 0.9})
			Sfx.play(&"pop", at)
	# his fake gold: a lie that costs you
	for i in range((dec.fakes as Array).size() - 1, -1, -1):
		var at: Vector3 = dec.fakes[i]
		for p: MapPlayer in world.players:
			if p.out or p.bubble or p.global_position.distance_to(at) > PICK_R:
				continue
			(dec.fakes as Array).remove_at(i)
			Session.add_coins(p.slot, -mini(10, Session.coins_of(p.slot)))
			Session.save_economy()
			Sfx.play(&"ui_back", at)
			_dark(p.slot, "%s took the Deceiver's fake gold - a lie!" % Session.tag_of(p.slot))
			break
	# him: a stomp, a pound or a spin hurts him; anything else, he bites
	var me: Vector3 = dec.at
	for p: MapPlayer in world.players:
		if p.out or p.bubble or p.carrier != null:
			continue
		var at := p.global_position
		var flat := _flat(at, me)
		var feet := at.y - MapPlayer.FEET
		var spun := p.spin_t > Tuning.SPIN_TIME - MapEnemies.SPIN_HIT_TIME and flat < MapEnemies.SPIN_BOX and absf(at.y - me.y) < 1.8
		var touch := flat < DECEIVER_REACH + MapEnemies.PLAYER_R and feet < me.y + 1.6 and at.y + 0.9 > me.y
		if not spun and not touch:
			continue
		var from_above := p.velocity.y < 0.0 and feet > me.y + 0.7
		var pounding: bool = p.pound != MapPlayer.Pound.NONE
		if spun or from_above or pounding or p.has_star():
			if float(dec.hurt_t) <= 0.0:
				_hit_deceiver(p)
			if from_above:
				p.bounce(STOMP_BOUNCE)
		elif float(dec.hurt_t) <= 0.0:
			world.hurt_player(p, me)


func decoy_at(d: int) -> Vector3:
	var lair: Vector3 = dec.lair
	var off: Vector3 = (dec.at as Vector3) - lair
	var a := TAU / 3.0 * float(d)
	return lair + Vector3(off.x * DetMath.cos(a) - off.z * DetMath.sin(a), off.y, off.x * DetMath.sin(a) + off.z * DetMath.cos(a))


func _hit_deceiver(p: MapPlayer) -> void:
	dec.hp = int(dec.hp) - (2 if Session.faith_armor(5) else 1)
	dec.hurt_t = 1.0
	Sfx.play(&"stomp", dec.at)
	Vfx.spawn("sparkle", (dec.at as Vector3) + Vector3.UP * 0.6, -1, {scale = 1.2})
	if int(dec.hp) > 0:
		return
	# beaten: the darkness lifts
	Session.faith_set_flag("deceiver")
	for i in shadows.size():
		if bool(shadows[i].alive):
			_dispel(i, null)
	for q: MapPlayer in world.players:
		Session.add_coins(q.slot, 100)
		if not q.out:
			_light(q.slot)
	Session.save_economy()
	world.pop_coins(dec.at, 10)
	Sfx.play(&"medal", dec.at)
	Vfx.spawn("sparkle", dec.at, -1, {scale = 3.0})
	var lair: Vector3 = dec.lair
	dec = {}
	chest = {}  # (his offer's gone with him)
	_free_node("deceiver")
	_free_node("chest")
	_say("The Deceiver is beaten - the darkness lifts! 100 coins each.\n%s" % Scripture.line(Scripture.VERSES[46]), 6.0)
	var burst := Glow.new(4.0, Color(1.0, 0.9, 0.55), 2.0)
	burst.position = lair + Vector3.UP
	add_child(burst)


func _chest_tick() -> void:
	var at: Vector3 = chest.at
	for p: MapPlayer in world.players:
		if p.out or p.bubble or p.global_position.distance_to(at + Vector3.UP * 0.5) > 1.4:
			continue
		if p.input == null or not p.input.just(InputFrame.GRAB):
			continue
		chest.open = true
		Session.faith_set_flag("chest")
		Session.add_coins(p.slot, CHEST_COINS)
		Session.save_economy()
		if not dec.is_empty():
			dec.hp = DECEIVER_HP  # (his strength back: what you gave him)
		Sfx.play(&"ui_back", at, 0.6)
		_dark(p.slot, "%s took the Deceiver's gold (%d coins)." % [Session.tag_of(p.slot), CHEST_COINS])
		_dark(p.slot, "")
		_dark(p.slot, "")
		_free_node("chest")
		return


# --- Sins ----------------------------------------------------------------------

## The market stall: Grab at its honesty box pays for one fruit; a fruit taken that isn't paid for is stolen.
func _stall_tick() -> void:
	var box: Vector3 = stall.box
	for p: MapPlayer in world.players:
		if p.out or p.bubble:
			continue
		if p.input != null and p.input.just(InputFrame.GRAB) and p.global_position.distance_to(box + Vector3.UP * 0.6) < 1.3:
			if Session.coins_of(p.slot) >= FRUIT_PRICE:
				Session.add_coins(p.slot, -FRUIT_PRICE)
				Session.save_economy()
				stall.paid[p.slot] = int(stall.paid.get(p.slot, 0)) + 1
				Sfx.play(&"coin", box)
				_say("%s paid %d coins at the honesty box. Take a fruit!" % [Session.tag_of(p.slot), FRUIT_PRICE], 2.0)
			else:
				Sfx.play(&"ui_back", box)
				_say("Not enough coins (a fruit is %d)." % FRUIT_PRICE, 2.0)
	var fruit: Array = stall.fruit
	for k in fruit.size():
		if fruit[k] == null:
			continue
		var at: Vector3 = fruit[k]
		for p: MapPlayer in world.players:
			if p.out or p.bubble or p.global_position.distance_to(at) > PICK_R:
				continue
			fruit[k] = null
			Session.queue_power(p.slot, "speed")
			p.set_powers(Session.map_powers_for(p.slot))
			Sfx.play(&"powerup", at)
			var node: Node3D = _nodes.get("stallfruit%d" % k)
			if node != null:
				node.visible = false
			if int(stall.paid.get(p.slot, 0)) > 0:
				stall.paid[p.slot] = int(stall.paid[p.slot]) - 1
				_say("%s bought a fresh fruit: a speed boost!" % Session.tag_of(p.slot), 2.0)
				_light(p.slot)  # (honest)
			else:
				_dark(p.slot, "%s took a fruit without paying: stealing. \"You must not steal.\" - Exodus 20:15" % Session.tag_of(p.slot))
			break


## A friend thrown (MapStacking): for a moment, harm that comes to them is the thrower's doing.
func thrown(by: MapPlayer, rider: MapPlayer) -> void:
	thrown_by[rider.slot] = [by.slot, int(world.tick)]


## Harm came to `p` (hurt, into the sea or a pit): thrown there by a friend just now, that's their sin.
func harmed(p: MapPlayer) -> void:
	var t: Array = thrown_by.get(p.slot, [])
	thrown_by.erase(p.slot)
	if t.is_empty() or int(world.tick) - int(t[1]) > THROWN_BLAME or int(t[0]) == p.slot:
		return
	_dark(int(t[0]), "%s threw %s into harm: hurting others. \"Love your neighbor as yourself.\" - Mark 12:31"
		% [Session.tag_of(int(t[0])), Session.tag_of(p.slot)])


## A pet thrown into the sea or a pit (MapCarry): cruelty.
func pet_harmed(by: MapPlayer) -> void:
	if by != null:
		_dark(by.slot, "%s threw a pet into harm: cruelty. \"The godly care for their animals.\" - Proverbs 12:10" % Session.tag_of(by.slot))


## A friend left in their bubble a long while, with you right there: neglect (each who was near, once).
func _neglect_tick(dt: float) -> void:
	for p: MapPlayer in world.players:
		if not p.bubble or p.dark:  # (a dark bubble waits for a player of Light: no one's neglecting it)
			bubble_t.erase(p.slot)
			continue
		var near: Array[MapPlayer] = []
		for q: MapPlayer in world.players:
			if q != p and not q.out and not q.bubble and _flat(q.global_position, p.global_position) < 12.0:
				near.append(q)
		if near.is_empty():
			continue
		var was := float(bubble_t.get(p.slot, 0.0))
		bubble_t[p.slot] = was + dt
		if was < NEGLECT_TIME and was + dt >= NEGLECT_TIME:
			for q in near:
				_dark(q.slot, "%s left %s in their bubble with no help: neglect. \"Share each other's burdens.\" - Galatians 6:2"
					% [Session.tag_of(q.slot), Session.tag_of(p.slot)])


## A sin from chat, on the same tick on every machine (RosterEvents "sin"; offline at once): kept, and a burden.
static func sin_event(on: Node, slot: int, why: String, light := false) -> void:
	var f: MapFaith = on.get("faith") if on != null else null
	if light:  # (kind words: a good deed)
		var was := Session.faith_burdened(slot)
		Session.faith_deed(slot, true)
		SoulLight.lift(slot, SoulLight.FIND)
		var hud_k = on.get("hud") if on != null else null
		if hud_k != null:
			hud_k.flash(why + ("\nForgiven - the burden is lifted!" if was and not Session.faith_burdened(slot) else ""), 3.0, null, Color(1.0, 0.82, 0.4))
		return
	if f != null:
		f._dark(slot, why)
		return
	Session.faith_deed(slot, false)
	SoulLight.sin(slot)
	var hud = on.get("hud") if on != null else null
	if hud != null:
		hud.flash_read("%s\n%s" % [why, Session.faith_after_sin()], why, 4.0, null, Color(0.55, 0.35, 0.75))


# --- Deeds ---------------------------------------------------------------------

## A good deed by `slot` (a burdened heart that has repented: forgiven).
func _light(slot: int) -> void:
	var was := Session.faith_burdened(slot)
	Session.faith_deed(slot, true)
	if was:
		_flash_burden(slot)


## A dark deed by `slot`: kept, and a burden to carry until they repent and do something good.
func _dark(slot: int, text: String) -> void:
	if _bot(slot):
		return  # (a bot has no soul to stain: it only follows)
	Session.faith_deed(slot, false)
	SoulLight.sin(slot)  # (deep in the Dark a while: it fades, but the burden stays till they repent)
	if text != "":
		_say("%s\n%s" % [text, Session.faith_after_sin()], 4.5, true, text)
		hold = maxf(hold, HOLD_TIME)


## A verse found: the island holds still a moment, its words up till they've been read aloud (_say's `words`: _aloud).
func _aloud(v: Array, before := "") -> String:
	hold = maxf(hold, HOLD_TIME)
	return ("%s " % before if before != "" else "") + verse_aloud(v)


func _bot(slot: int) -> bool:
	var devs = world.get("_devices")
	return devs is Dictionary and BotBrain.is_bot(int((devs as Dictionary).get(slot, 0)))


## Where `slot` stands between the Dark (-1) and the Light (1), by their deeds - and the light is always greater:
## a good deed counts double, and a forgiven heart stands in the light whatever it did before.
static func soul(slot: int) -> float:
	var d: Array = Session.faith_deeds(slot)
	var s := clampf((2.0 * float(d[0]) - float(d[1])) / (2.0 * float(d[0]) + float(d[1]) + 2.0), -1.0, 1.0)
	if current != null and current.judgment != null and current.judgment.chained.has(slot):
		return -0.9  # (chained before the throne: every heart burdened)
	if (Session.faith.get("saved", {}) as Dictionary).has(slot) and not Session.faith_burdened(slot):
		s = maxf(s, 0.6)  # (saved by grace: the light's theirs)
	return minf(s, -0.2) if Session.faith_burdened(slot) else maxf(s, 0.2)


## The players who count for the party's Light or Dark (bots don't: they only follow).
func party() -> Array[MapPlayer]:
	var out: Array[MapPlayer] = []
	for p: MapPlayer in world.players:
		if not p.out and not _bot(p.slot) and not (p.bubble and p.dark):  # (in a dark bubble: waiting at the chapel)
			out.append(p)
	return out


## The party all in the Dark (every one of them burdened): their levels are the Dark versions.
func party_dark() -> bool:
	var ps := party()
	if ps.is_empty():
		return false
	for p in ps:
		if not Session.faith_burdened(p.slot):
			return false
	return true


func _flash_burden(slot: int) -> void:
	if not Session.faith_burdened(slot):
		_say("%s repented and is forgiven!\n%s" % [Session.tag_of(slot), Scripture.line(FORGIVEN)], 5.0, false,
			"%s is forgiven. %s. %s" % [Session.tag_of(slot), FORGIVEN[1], FORGIVEN[0]])
	elif Session.faith_repented(slot):
		_say("%s repented. Now do something good: rescue a friend, find a scroll, drive away a shadow." % Session.tag_of(slot), 4.0)
	else:
		_say("%s did something good. Now repent at a chapel (stand still in it to pray)." % Session.tag_of(slot), 4.0)


## Held back (WorldMap: levels, pipes and fast travel) while the party is split between the Light and the Dark:
## they go on together, all in the Light or all in the Dark (and a Dark party plays the Dark version). True when held.
func blocked(_p: MapPlayer) -> bool:
	var dark: Array[String] = []
	var light: Array[String] = []
	for q in party():
		(dark if Session.faith_burdened(q.slot) else light).append(Session.tag_of(q.slot))
	if dark.is_empty() or light.is_empty():
		return false
	Sfx.play(&"ui_back")
	_say("Go on together: everyone in the Light, or everyone in the Dark.\nIn the Dark: %s. Repent at a chapel and do something good - the light is always greater."
		% ", ".join(dark), 3.5, true)
	return true


## WorldMap._tick while a verse or a sin holds the island still.
func hold_tick(dt: float) -> void:
	hold = maxf(hold - dt, 0.0)
	for p: MapPlayer in world.players:
		p.input = InputFrame.empty()


## A hit (WorldMap.hurt_player): true when it's stopped here - the sanctuary, or the breastplate.
func on_hurt(p: MapPlayer) -> bool:
	if in_chapel(p.global_position):
		return true
	if Session.faith_armor(1) and float(breast_cd.get(p.slot, 0.0)) <= 0.0:
		breast_cd[p.slot] = BREAST_CD
		p.invuln = maxf(p.invuln, 1.0)
		Sfx.play(&"bump", p.global_position, 1.4)
		Vfx.spawn("sparkle", p.global_position + Vector3.UP * 0.5, -1, {scale = 0.8})
		return true
	return false


## Knocked out (WorldMap.hurt_player): the Helmet of Salvation saves you once an island.
func helmet_save(p: MapPlayer) -> bool:
	if not Session.faith_armor(4) or helmet_used.has(p.slot):
		return false
	helmet_used[p.slot] = true
	p.global_position = map.safe_spot(p.last_safe, p.slot)
	p.velocity = Vector3.ZERO
	p.invuln = maxf(p.invuln, Tuning.ANKH_INVULN)
	Sfx.play(&"powerup", p.global_position, 1.1)
	Vfx.spawn("sparkle", p.global_position)
	_say("The Helmet of Salvation saved %s!" % Session.tag_of(p.slot), 2.5)
	return true


## Enemies can't come into the sanctuary (after they move: pushed back out to its edge).
func keep_out(foes: Array) -> void:
	if chapel == Vector3.INF:
		return
	for f in foes:
		if not f.alive or f.ai == MapEnemies.AI.BOSS:
			continue
		var d := Vector3(f.at.x - chapel.x, 0, f.at.z - chapel.z)
		var l := d.length()
		if l < CHAPEL_R + 0.5 and absf(f.at.y - chapel.y) < 3.0:
			var out := d / l if l > 0.001 else Vector3.RIGHT
			f.at = Vector3(chapel.x, f.at.y, chapel.z) + out * (CHAPEL_R + 0.5)


func _say(text: String, seconds: float, dark := false, words := "", icon: Texture2D = null) -> void:
	var hud = world.get("hud")
	if hud != null:
		hud.flash_read(text, words, seconds, icon, Color(0.55, 0.35, 0.75) if dark else Color(1.0, 0.85, 0.4))


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func state_values() -> PackedFloat64Array:
	var v := PackedFloat64Array([shadows.size(), pickups.size(), int(dec.is_empty()), int(chest.is_empty()), Session.day_clock(), int(_night_was)])
	for s in shadows:
		v.append_array(PackedFloat64Array([int(s.alive), s.at.x, s.at.y, s.at.z, s.fade]))
	for u in pickups:
		v.append(int(u.taken))
	for d: Dictionary in [light_t, pray_t, breast_cd]:
		var keys := d.keys()
		keys.sort()
		for k in keys:
			v.append_array(PackedFloat64Array([k, d[k]]))
	v.append_array(PackedFloat64Array([prayed.size(), helmet_used.size(), hold]))
	if not dec.is_empty():
		v.append_array(PackedFloat64Array([dec.hp, dec.t, dec.hurt_t, int(dec.awake), dec.cycle, (dec.decoys as Array).size(),
			(dec.fakes as Array).size(), dec.at.x, dec.at.z]))
	if not chest.is_empty():
		v.append(int(chest.open))
	if not stall.is_empty():
		for k in (stall.fruit as Array).size():
			v.append(int(stall.fruit[k] == null))
		var keys: Array = (stall.paid as Dictionary).keys()
		keys.sort()
		for k in keys:
			v.append_array(PackedFloat64Array([k, stall.paid[k]]))
	var tk := thrown_by.keys()
	tk.sort()
	for k in tk:
		v.append_array(PackedFloat64Array([k, thrown_by[k][0], thrown_by[k][1]]))
	if judgment != null:
		v.append_array(judgment.state_values())
	var bk := bubble_t.keys()
	bk.sort()
	for k in bk:
		v.append_array(PackedFloat64Array([k, bubble_t[k]]))
	return v


# ============================================================================
# Presentation: models, glows, whispers
# ============================================================================

func _process(delta: float) -> void:
	_t += delta
	# shadows: where the sim has them, fading in the light; a dispelled one leaves its truth a moment
	for i in shadows.size():
		var node: Node3D = _nodes.get("shadow%d" % i)
		if node == null:
			if bool(shadows[i].alive):
				_shadow_model(i)  # (back at nightfall)
			continue
		var s: Dictionary = shadows[i]
		if bool(s.alive) and node.has_meta(&"gone_t"):  # (driven off, and back before its truth had faded: whole again)
			node.remove_meta(&"gone_t")
			for ch in node.get_children():
				if ch is Node3D:
					(ch as Node3D).visible = true
		if not bool(s.alive):
			var truth: Label3D = node.get_node_or_null("Words")
			if truth != null and node.has_meta(&"truth"):
				truth.text = str(node.get_meta(&"truth"))
				truth.modulate = Color(1.0, 0.95, 0.7)
				node.remove_meta(&"truth")
				node.set_meta(&"gone_t", 0.0)
			for ch in node.get_children():
				if ch != truth and ch is Node3D:
					(ch as Node3D).visible = false
			var g := float(node.get_meta(&"gone_t", 0.0)) + delta
			node.set_meta(&"gone_t", g)
			node.position.y += delta * 0.4
			if g > 2.5:
				node.queue_free()
				_nodes.erase("shadow%d" % i)
			continue
		node.position = node.position.lerp(s.at, minf(delta * 12.0, 1.0)) + Vector3.UP * sin(_t * 2.0 + i) * 0.003
		node.scale = Vector3.ONE * (1.0 - float(s.fade) / SHADOW_FADE * 0.6)
		var words: Label3D = node.get_node_or_null("Words")
		if words != null:  # its whisper: a lie every few seconds while someone's near
			var near := false
			for p: MapPlayer in world.players:
				if _flat(p.global_position, s.at) < 7.0:
					near = true
			words.visible = near
			words.text = LIES[(int(_t / 4.0) + i * 3) % LIES.size()]
	# pickups bob and turn
	for i in pickups.size():
		var node: Node3D = _nodes.get("pickup%d" % i)
		if node != null:
			node.position = (pickups[i].at as Vector3) + Vector3.UP * sin(_t * 2.2 + i) * 0.12
			node.rotation.y = _t * 1.4 + i
	# the light round whoever carries it
	for p: MapPlayer in world.players:
		var on := float(light_t.get(p.slot, 0.0)) > 0.0 and not p.out
		var lamp: Node3D = _lamps.get(p.slot)
		if on and lamp == null:
			lamp = _lamp()
			add_child(lamp)
			_lamps[p.slot] = lamp
		if lamp != null:
			lamp.visible = on
			if on:
				lamp.position = p.global_position
				var left := float(light_t.get(p.slot, 0.0))
				lamp.scale = Vector3.ONE * (0.75 + 0.25 * clampf(left / 5.0, 0.0, 1.0))
	_auras_present(delta)
	_deceiver_present(delta)


## Each soul's aura: a warm gold glow with motes rising round someone in the Light; a smoky violet dark with
## wisps circling round someone in the Dark, deeper the further they've gone - and the light's always the
## bigger and the brighter of the two.
func _auras_present(delta: float) -> void:
	for p: MapPlayer in world.players:
		var a: Node3D = _auras.get(p.slot)
		if p.out or _bot(p.slot) or not Session.experimental():
			if a != null:
				a.visible = false
			continue
		var s := soul(p.slot)
		var dark := s < 0.0
		if a == null or bool(a.get_meta(&"dark")) != dark:
			if a != null:
				a.queue_free()
			a = _aura(dark)
			add_child(a)
			_auras[p.slot] = a
		a.visible = true
		a.position = p.global_position + Vector3.UP * 0.1
		var k := absf(s)
		var glow := a.get_child(0) as Node3D
		glow.scale = Vector3.ONE * ((0.8 + 0.5 * k) if not dark else (0.6 + 0.35 * k))
		var motes := a.get_child(1) as Node3D
		motes.rotation.y += delta * (1.2 if not dark else -0.8)
		var n := motes.get_child_count()
		for i in n:
			var m := motes.get_child(i) as Node3D
			var ph := fposmod(_t * (0.6 if not dark else 0.9) + float(i) / float(n), 1.0)
			if dark:
				m.position.y = 0.7 + sin(_t * 2.0 + i) * 0.35
				m.scale = Vector3.ONE * (0.7 + 0.5 * k)
			else:
				m.position.y = ph * 1.9
				m.scale = Vector3.ONE * (1.0 - ph * 0.7)


func _aura(dark: bool) -> Node3D:
	var a := Node3D.new()
	a.set_meta(&"dark", dark)
	var g := Glow.new(2.6 if not dark else 2.0, Color(1.0, 0.86, 0.45) if not dark else Color(0.16, 0.05, 0.24),
		0.42 if not dark else 0.55, dark)
	g.position = Vector3.UP * 0.75
	a.add_child(g)
	var motes := Node3D.new()
	a.add_child(motes)
	for i in 6:
		var ang := TAU * float(i) / 6.0
		var m := Node3D.new()
		var r := 0.65 if dark else 0.55
		motes.add_child(m)
		var holder := Node3D.new()
		holder.position = Vector3(cos(ang), 0.0, sin(ang)) * r
		m.add_child(holder)
		if dark:
			_part(holder, MapBuilder._ball(0.07, 0.14), Vector3.ZERO, Color(0.12, 0.03, 0.18))
			_part(holder, MapBuilder._ball(0.04, 0.08), Vector3(0, 0.12, 0), Color(0.3, 0.1, 0.4))
		else:
			_part(holder, MapBuilder._ball(0.035, 0.07), Vector3.ZERO, Color(1.0, 0.95, 0.7), Vector3.ZERO, true)
	return a


func _deceiver_present(_delta: float) -> void:
	var node: Node3D = _nodes.get("deceiver")
	if node == null or dec.is_empty():
		return
	var me: Vector3 = dec.at
	node.position = me
	var lair: Vector3 = dec.lair
	var tangent := Vector3(-(me.z - lair.z), 0, me.x - lair.x)
	if tangent.length_squared() > 0.001:
		node.look_at(node.global_position + tangent, Vector3.UP)
	node.visible = float(dec.hurt_t) <= 0.0 or int(_t * 12.0) % 2 == 0
	_wiggle(node)
	var truth := Session.faith_armor(0)  # the Belt of Truth: his copies and his gold show for what they are
	for d in [1, 2]:
		var cp: Node3D = _nodes.get("decoy%d" % d)
		if cp == null:
			continue
		cp.visible = bool(dec.awake) and (dec.decoys as Array).has(d)
		if cp.visible:
			cp.position = decoy_at(d)
			cp.rotation = node.rotation
			cp.rotation.y += TAU / 3.0 * d
			_wiggle(cp)
			for mi in cp.find_children("*", "MeshInstance3D", true, false):
				(mi as GeometryInstance3D).transparency = 0.6 if truth else 0.0
	var fakes: Array = dec.fakes
	for k in 3:
		var f: Node3D = _nodes.get("fake%d" % k)
		if f == null:
			continue
		f.visible = k < fakes.size() and bool(dec.awake)
		if f.visible:
			f.position = fakes[k]
			f.rotation.y = _t * 3.0
			(f.get_child(0) as GeometryInstance3D).transparency = 0.55 if truth else 0.0


func _wiggle(node: Node3D) -> void:
	var i := 0
	for seg in node.get_children():
		if seg is Node3D and (seg as Node3D).has_meta(&"seg"):
			(seg as Node3D).position.x = sin(_t * 4.0 - float(i) * 0.7) * 0.12 * float(i) / 6.0
			i += 1


func _free_node(key: String) -> void:
	var n: Node = _nodes.get(key)
	if n != null:
		n.queue_free()
	_nodes.erase(key)
	if key == "deceiver":
		for k in ["decoy1", "decoy2", "fake0", "fake1", "fake2", "lair"]:
			_free_node(k)


# --- Models (each a little built thing: many parts, many colours) -----------------

static var _merged_plain: StandardMaterial3D
static var _merged_glow: ShaderMaterial

## A model's still parts drawn as two meshes (the plain ones and the glowing ones) instead of one each - each part was
## two draw calls (its ink line too), and the throne alone had 130 of them. `skip`: nodes whose parts move (a door, the
## scales' beam): left as they are. Parts with a texture, see-through or a material of their own stay too. The look
## is the same: each part's colour goes into its vertices, toon-lit, ink-lined. Presentation only.
## `more`: pieces that were never made into nodes at all, [mesh, transform, colour, glowing?] each.
static func merge_parts(root: Node3D, skip: Array, shadows := false, more: Array = []) -> void:
	var plain := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	var glow := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	var done: Array[MeshInstance3D] = []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.material_override as StandardMaterial3D
		if mi.mesh == null or mat == null or mat.albedo_texture != null or mi.get_child_count() > 0 or not mi.visible \
				or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var t := mi.transform
		var up := mi.get_parent()
		var moving := false
		while up != root and up is Node3D:
			if skip.has(up):
				moving = true
				break
			t = (up as Node3D).transform * t
			up = up.get_parent()
		if moving or up != root:
			continue
		for s in mi.mesh.get_surface_count():
			MapBuilder.bake_surface(glow if mat.emission_enabled else plain, mi.mesh, s, t, mat)
		done.append(mi)
	if done.size() < 2 and more.is_empty():
		return
	if not more.is_empty():
		var paint := StandardMaterial3D.new()
		for piece: Array in more:
			paint.albedo_color = piece[2]
			for s in (piece[0] as Mesh).get_surface_count():
				MapBuilder.bake_surface(glow if piece[3] else plain, piece[0], s, piece[1], paint)
	for mi in done:
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	if _merged_plain == null:
		_merged_plain = StandardMaterial3D.new()
		_merged_plain.vertex_color_use_as_albedo = true
		_merged_plain.vertex_color_is_srgb = true
		_merged_plain.roughness = 0.55
		_merged_plain.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		_merged_plain.metallic_specular = 0.1
		_merged_plain.next_pass = InkLines.hull()
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode diffuse_toon;
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	EMISSION = c * 1.1;
	ROUGHNESS = 0.55;
	SPECULAR = 0.1;
}
"""
		_merged_glow = ShaderMaterial.new()
		_merged_glow.shader = sh
		_merged_glow.next_pass = InkLines.hull()
	for k in 2:
		var part: Array = plain if k == 0 else glow
		if (part[0] as PackedVector3Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part[0]
		arrays[Mesh.ARRAY_NORMAL] = part[1]
		arrays[Mesh.ARRAY_COLOR] = part[2]
		arrays[Mesh.ARRAY_INDEX] = part[3]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var merged := MeshInstance3D.new()
		merged.name = "Merged" if k == 0 else "MergedGlow"
		merged.mesh = mesh
		merged.material_override = _merged_plain if k == 0 else _merged_glow
		merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(merged)


func _part(parent: Node3D, mesh: Mesh, at: Vector3, col: Color, rot := Vector3.ZERO, glow := false) -> MeshInstance3D:
	var mi := MapBuilder._part(parent, mesh, at, col, rot, glow)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _words(parent: Node3D, at: Vector3, text: String, size := 20, col := Color(1, 0.95, 0.75)) -> Label3D:
	var l := MapBuilder.label(parent, at, text, size)
	l.modulate = col
	l.width = 560.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## A little white chapel, open on all sides so you walk in: four posts, a pitched roof, a bell tower with
## a gold cross, an altar with a candle each side and an open Bible, two pews, stained glass in its gable.
func _chapel_model(at: Vector3) -> void:
	var c := Node3D.new()
	c.name = "Chapel"
	c.position = at
	add_child(c)
	var white := Color(0.95, 0.93, 0.88)
	var stone := Color(0.62, 0.6, 0.6)
	var roof := Color(0.55, 0.22, 0.18)
	var wood := Color(0.5, 0.32, 0.18)
	var gold := Color(1.0, 0.82, 0.35)
	_part(c, MapBuilder._slab(Vector3(4.6, 0.18, 4.6)), Vector3(0, 0.09, 0), stone)
	_part(c, MapBuilder._slab(Vector3(4.2, 0.05, 4.2)), Vector3(0, 0.2, 0), Color(0.7, 0.2, 0.2))  # (a red carpet)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_part(c, MapBuilder._slab(Vector3(0.32, 2.6, 0.32)), Vector3(x * 2.0, 1.4, z * 2.0), white)
			_part(c, MapBuilder._slab(Vector3(0.42, 0.2, 0.42)), Vector3(x * 2.0, 0.28, z * 2.0), stone)
			_part(c, MapBuilder._slab(Vector3(0.42, 0.16, 0.42)), Vector3(x * 2.0, 2.72, z * 2.0), stone)
	for side in [-1.0, 1.0]:  # the roof's two slopes
		_part(c, MapBuilder._slab(Vector3(4.9, 0.14, 2.75)), Vector3(0, 3.35, side * 1.15), roof, Vector3(side * 0.55, 0, 0))
	_part(c, MapBuilder._slab(Vector3(4.9, 0.12, 0.2)), Vector3(0, 3.92, 0), roof.darkened(0.3))  # (the ridge)
	for x in [-2.35, 2.35]:  # the gables, with stained glass
		_part(c, MapBuilder._slab(Vector3(0.1, 0.9, 2.8)), Vector3(x, 3.15, 0), white)
		for k in 4:
			_part(c, MapBuilder._slab(Vector3(0.12, 0.28, 0.28)), Vector3(x, 3.1 + (k / 2) * 0.32, -0.16 + (k % 2) * 0.32),
				[Color(0.3, 0.5, 1.0), Color(1.0, 0.8, 0.2), Color(0.9, 0.2, 0.3), Color(0.3, 0.8, 0.4)][k], Vector3.ZERO, true)
	# the bell tower and its cross
	_part(c, MapBuilder._slab(Vector3(0.9, 0.9, 0.9)), Vector3(0, 4.35, 0), white)
	_part(c, MapBuilder._cyl(0.0, 0.7, 0.9, 4), Vector3(0, 5.25, 0), roof, Vector3(0, PI * 0.25, 0))
	_part(c, MapBuilder._cyl(0.18, 0.26, 0.3, 8), Vector3(0, 4.25, 0), gold)  # (the bell)
	_part(c, MapBuilder._slab(Vector3(0.1, 0.9, 0.1)), Vector3(0, 6.05, 0), gold, Vector3.ZERO, true)
	_part(c, MapBuilder._slab(Vector3(0.5, 0.1, 0.1)), Vector3(0, 6.2, 0), gold, Vector3.ZERO, true)
	# the altar: a cloth, candles, an open Bible
	_part(c, MapBuilder._slab(Vector3(0.9, 0.8, 0.5)), Vector3(0, 0.6, -1.4), wood)
	_part(c, MapBuilder._slab(Vector3(0.95, 0.04, 0.55)), Vector3(0, 1.02, -1.4), white)
	_part(c, MapBuilder._slab(Vector3(0.12, 0.6, 0.02)), Vector3(0, 0.75, -1.14), gold)  # (the cloth's gold cross)
	_part(c, MapBuilder._slab(Vector3(0.3, 0.02, 0.12)), Vector3(0, 0.85, -1.14), gold)
	for x in [-0.36, 0.36]:
		_part(c, MapBuilder._cyl(0.04, 0.04, 0.22, 6), Vector3(x, 1.15, -1.4), Color(1.0, 0.97, 0.9))
		_part(c, MapBuilder._ball(0.04, 0.08), Vector3(x, 1.3, -1.4), Color(1.0, 0.7, 0.2), Vector3.ZERO, true)
	for side in [-1.0, 1.0]:
		_part(c, MapBuilder._slab(Vector3(0.26, 0.04, 0.34)), Vector3(side * 0.13, 1.07, -1.4), Color(0.98, 0.96, 0.9), Vector3(0, 0, -side * 0.15))
	_part(c, MapBuilder._slab(Vector3(0.02, 0.05, 0.34)), Vector3(0, 1.07, -1.4), Color(0.6, 0.1, 0.1))
	for z in [0.3, 1.2]:  # two rows of pews, an aisle between up to the altar
		for x in [-1.1, 1.1]:
			_part(c, MapBuilder._slab(Vector3(1.3, 0.1, 0.4)), Vector3(x, 0.55, z), wood)
			_part(c, MapBuilder._slab(Vector3(1.3, 0.5, 0.08)), Vector3(x, 0.8, z + 0.2), wood.darkened(0.15))
			for e in [-0.55, 0.55]:
				_part(c, MapBuilder._slab(Vector3(0.08, 0.5, 0.4)), Vector3(x + e, 0.3, z), wood.darkened(0.25))
	_chapel_solids(c)
	_words(c, Vector3(0, 7.0, 0), "Chapel\nStand still inside to pray" if Session.experimental() else "Chapel", 22)
	MapFaith.merge_parts(c, [])  # (its still parts: two meshes, not dozens)
	var glow := Glow.new(1.6, Color(1.0, 0.85, 0.45), 0.45)
	glow.position = Vector3(0, 1.3, -1.4)
	c.add_child(glow)


## The chapel's solid parts (MapCollide finds them: fixed boxes): its four posts, the altar, the pews.
## The middle's open, the aisle down it wide enough to walk up to the altar and kneel.
func _chapel_solids(c: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "ChapelSolid"
	body.set_meta(&"fixed", true)
	c.add_child(body)
	var boxes: Array = []
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			boxes.append([Vector3(x * 2.0, 1.4, z * 2.0), Vector3(0.42, 2.8, 0.42)])
	boxes.append([Vector3(0, 0.6, -1.4), Vector3(0.9, 1.2, 0.5)])
	for z in [0.3, 1.2]:
		for x in [-1.1, 1.1]:
			boxes.append([Vector3(x, 0.52, z + 0.05), Vector3(1.3, 1.04, 0.5)])
	for b: Array in boxes:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b[1]
		cs.shape = sh
		cs.position = b[0]
		body.add_child(cs)
	# its roof, open underneath, the gables, and the bell tower with its spire
	MapBuilder.gable_collider(body, Vector3.ZERO, Vector2(2.45, 2.32), 2.71, 4.12, 0, 0.17)
	for x in [-2.35, 2.35]:
		MapBuilder.box_collider(body, Vector3(x, 3.15, 0), Vector3(0.1, 0.9, 2.8))
	MapBuilder.box_collider(body, Vector3(0, 4.35, 0), Vector3(0.9, 0.9, 0.9))
	MapBuilder.spire_collider(body, Vector3.ZERO, 0.5, 4.8, 5.7)


## A verse scroll: rolled parchment, gold knobs, a red ribbon and seal.
static func scroll_model() -> Node3D:
	var n := Node3D.new()
	var gold := Color(1.0, 0.82, 0.35)
	var paper := Color(0.95, 0.88, 0.7)
	MapBuilder._part(n, MapBuilder._cyl(0.14, 0.14, 0.62, 10), Vector3.ZERO, paper, Vector3(0, 0, PI * 0.5))
	for s in [-1.0, 1.0]:
		MapBuilder._part(n, MapBuilder._cyl(0.17, 0.17, 0.06, 10), Vector3(s * 0.3, 0, 0), paper.darkened(0.15), Vector3(0, 0, PI * 0.5))
		MapBuilder._part(n, MapBuilder._ball(0.06, 0.12), Vector3(s * 0.38, 0, 0), gold)
	MapBuilder._part(n, MapBuilder._cyl(0.15, 0.15, 0.08, 10), Vector3.ZERO, Color(0.8, 0.1, 0.15), Vector3(0, 0, PI * 0.5))
	MapBuilder._part(n, MapBuilder._cyl(0.06, 0.06, 0.03, 8), Vector3(0, 0, 0.15), Color(0.65, 0.05, 0.1), Vector3(PI * 0.5, 0, 0))
	for s in [-1.0, 1.0]:
		MapBuilder._part(n, MapBuilder._slab(Vector3(0.05, 0.22, 0.02)), Vector3(s * 0.04, -0.18, 0.13), Color(0.8, 0.1, 0.15), Vector3(0, 0, s * 0.3))
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _pickup_model(i: int) -> void:
	var u: Dictionary = pickups[i]
	var n := Node3D.new()
	n.position = u.at
	add_child(n)
	_nodes["pickup%d" % i] = n
	var gold := Color(1.0, 0.82, 0.35)
	match str(u.kind):
		"scroll":
			n.add_child(scroll_model())
		"fruit":
			var f: Array = FRUITS[int(u.n)]
			var col: Color = f[1]
			match int(f[2]):
				0:
					_part(n, MapBuilder._ball(0.24, 0.46), Vector3.ZERO, col)
					_part(n, MapBuilder._ball(0.1, 0.16), Vector3(0.08, 0.08, 0.14), col.lightened(0.35))  # (its shine)
				1:
					_part(n, MapBuilder._ball(0.18, 0.56), Vector3.ZERO, col)
					_part(n, MapBuilder._ball(0.08, 0.16), Vector3(0.06, 0.12, 0.1), col.lightened(0.35))
				2:
					for k in 7:
						var a := float(k) * 1.1
						_part(n, MapBuilder._ball(0.1, 0.2), Vector3(cos(a) * 0.11, 0.1 - float(k) * 0.05, sin(a) * 0.11), col.lightened(0.08 * float(k % 3)))
			_part(n, MapBuilder._cyl(0.02, 0.03, 0.16, 6), Vector3(0, 0.28, 0), Color(0.4, 0.26, 0.12))
			_part(n, MapBuilder._slab(Vector3(0.18, 0.02, 0.09)), Vector3(0.09, 0.32, 0), Color(0.3, 0.7, 0.25), Vector3(0, 0, 0.4))
			_words(n, Vector3(0, 0.7, 0), str(f[0]), 18, col.lightened(0.4))
		"armor":
			var steel := Color(0.78, 0.8, 0.86)
			match int(u.n):
				0:  # the belt
					_part(n, MapBuilder._cyl(0.32, 0.32, 0.12, 14), Vector3.ZERO, Color(0.5, 0.32, 0.18))
					_part(n, MapBuilder._slab(Vector3(0.2, 0.16, 0.06)), Vector3(0, 0, 0.33), gold, Vector3.ZERO, true)
				1:  # the breastplate
					_part(n, MapBuilder._slab(Vector3(0.6, 0.7, 0.18)), Vector3.ZERO, steel)
					_part(n, MapBuilder._slab(Vector3(0.08, 0.5, 0.04)), Vector3(0, 0, 0.1), gold, Vector3.ZERO, true)
					_part(n, MapBuilder._slab(Vector3(0.34, 0.08, 0.04)), Vector3(0, 0.1, 0.1), gold, Vector3.ZERO, true)
				2:  # the shoes
					for s in [-1.0, 1.0]:
						_part(n, MapBuilder._slab(Vector3(0.2, 0.16, 0.42)), Vector3(s * 0.15, 0, 0), Color(0.55, 0.36, 0.2))
						_part(n, MapBuilder._slab(Vector3(0.21, 0.04, 0.43)), Vector3(s * 0.15, -0.08, 0), gold)
				3:  # the shield
					_part(n, MapBuilder._cyl(0.42, 0.42, 0.08, 16), Vector3.ZERO, steel, Vector3(PI * 0.5, 0, 0))
					_part(n, MapBuilder._slab(Vector3(0.1, 0.56, 0.04)), Vector3(0, 0, 0.06), gold, Vector3.ZERO, true)
					_part(n, MapBuilder._slab(Vector3(0.4, 0.1, 0.04)), Vector3(0, 0.08, 0.06), gold, Vector3.ZERO, true)
				4:  # the helmet
					_part(n, MapBuilder._ball(0.3, 0.6, true), Vector3.ZERO, steel)
					_part(n, MapBuilder._slab(Vector3(0.08, 0.2, 0.5)), Vector3(0, 0.3, 0), gold, Vector3.ZERO, true)
				5:  # the sword
					_part(n, MapBuilder._slab(Vector3(0.08, 0.8, 0.03)), Vector3(0, 0.2, 0), steel.lightened(0.2), Vector3.ZERO, true)
					_part(n, MapBuilder._slab(Vector3(0.36, 0.06, 0.06)), Vector3(0, -0.22, 0), gold)
					_part(n, MapBuilder._slab(Vector3(0.06, 0.22, 0.06)), Vector3(0, -0.36, 0), Color(0.45, 0.28, 0.15))
			_part(n, MapBuilder._cyl(0.5, 0.6, 0.12, 12), Vector3(0, -0.85, 0), Color(0.6, 0.6, 0.62))  # (its stone)
			_words(n, Vector3(0, 0.9, 0), str(ARMOR[int(u.n)][0]), 18, gold.lightened(0.3))
	var glow := Glow.new(1.3, gold, 0.5)
	n.add_child(glow)


## A shadow: dark smoke round two pale eyes, its lie over it.
func _shadow_model(i: int) -> void:
	var n := Node3D.new()
	n.position = shadows[i].at
	add_child(n)
	_nodes["shadow%d" % i] = n
	var ink := Color(0.06, 0.04, 0.1)
	for k in 7:
		var a := float(k) * 0.9
		var mi := _part(n, MapBuilder._ball(0.22 + 0.04 * float(k % 3), 0.42), Vector3(cos(a) * 0.18, float(k) * 0.08 - 0.15, sin(a) * 0.18),
			ink.lightened(0.05 * float(k % 3)))
		mi.transparency = 0.25
	_part(n, MapBuilder._ball(0.3, 0.6), Vector3(0, 0.3, 0), ink)
	for s in [-1.0, 1.0]:
		_part(n, MapBuilder._ball(0.05, 0.08), Vector3(s * 0.1, 0.38, 0.26), Color(0.9, 0.2, 0.25), Vector3.ZERO, true)
	var words := _words(n, Vector3(0, 1.1, 0), "", 16, Color(0.75, 0.6, 0.85))
	words.name = "Words"


## The Deceiver: a long dark serpent, purple and black bands, gold eyes, a forked tongue; his copies alike.
func _deceiver_model() -> void:
	_nodes["deceiver"] = _serpent()
	for d in [1, 2]:
		var cp := _serpent()
		cp.visible = false
		_nodes["decoy%d" % d] = cp
	for k in 3:  # his fake gold
		var f := Node3D.new()
		add_child(f)
		_part(f, MapBuilder._cyl(0.22, 0.22, 0.06, 14), Vector3.ZERO, Color(1.0, 0.8, 0.2), Vector3(PI * 0.5, 0, 0), true)
		f.visible = false
		_nodes["fake%d" % k] = f
	var lair := Node3D.new()  # his lair: a dark ring on the sand
	lair.position = dec.lair
	add_child(lair)
	_nodes["lair"] = lair
	for k in 12:
		var a := TAU * float(k) / 12.0
		_part(lair, MapBuilder._slab(Vector3(0.5, 0.1, 0.3)), Vector3(cos(a) * DECEIVER_ORBIT, 0.05, sin(a) * DECEIVER_ORBIT),
			Color(0.15, 0.08, 0.2), Vector3(0, -a, 0))
	_words(lair, Vector3(0, 3.2, 0), "The Deceiver's lair\n\"%s\" - %s" % ANSWER, 20, Color(1.0, 0.9, 0.7))


func _serpent() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var dark := Color(0.16, 0.08, 0.22)
	var band := Color(0.38, 0.12, 0.45)
	for k in 7:  # the body, tail to neck
		var seg := _part(n, MapBuilder._ball(0.3 - float(k) * 0.015, 0.5), Vector3(0, 0.3, 1.4 - float(k) * 0.38), dark if k % 2 == 0 else band)
		seg.set_meta(&"seg", true)
	_part(n, MapBuilder._ball(0.36, 0.5), Vector3(0, 0.55, -1.3), dark)                 # the head
	_part(n, MapBuilder._slab(Vector3(0.34, 0.12, 0.3)), Vector3(0, 0.5, -1.62), band)    # the snout
	for s in [-1.0, 1.0]:
		_part(n, MapBuilder._ball(0.07, 0.12), Vector3(s * 0.17, 0.7, -1.5), Color(1.0, 0.8, 0.1), Vector3.ZERO, true)
		_part(n, MapBuilder._slab(Vector3(0.02, 0.02, 0.14)), Vector3(s * 0.03, 0.46, -1.85), Color(0.85, 0.1, 0.2), Vector3(0, s * 0.3, 0))
	_part(n, MapBuilder._slab(Vector3(0.03, 0.02, 0.16)), Vector3(0, 0.46, -1.74), Color(0.85, 0.1, 0.2))
	return n


func _chest_model() -> void:
	var n := Node3D.new()
	n.position = chest.at
	add_child(n)
	_nodes["chest"] = n
	var gold := Color(1.0, 0.78, 0.2)
	var dark := Color(0.2, 0.1, 0.25)
	_part(n, MapBuilder._slab(Vector3(1.0, 0.6, 0.7)), Vector3(0, 0.3, 0), dark)
	_part(n, MapBuilder._slab(Vector3(1.04, 0.3, 0.74)), Vector3(0, 0.75, 0), dark.lightened(0.1))
	for x in [-0.4, 0.0, 0.4]:
		_part(n, MapBuilder._slab(Vector3(0.08, 0.92, 0.76)), Vector3(x, 0.46, 0), gold, Vector3.ZERO, true)
	for k in 5:  # the gold spilling out
		_part(n, MapBuilder._cyl(0.12, 0.12, 0.04, 10), Vector3(-0.3 + float(k) * 0.15, 0.95, 0.1 * float(k % 2)), gold, Vector3(0.3, 0, 0.2), true)
	_words(n, Vector3(0, 2.0, 0), "\"%s\" - %s\n(Grab to take it)" % TEMPTED, 18, Color(0.85, 0.7, 1.0))


## A market stall: a counter under a striped awning, crates, three fruits on top, a sign, and an honesty box.
func _stall_model() -> void:
	var n := Node3D.new()
	n.position = stall.at
	add_child(n)
	_nodes["stall"] = n
	var wood := Color(0.55, 0.36, 0.2)
	_part(n, MapBuilder._slab(Vector3(1.8, 0.9, 0.7)), Vector3(0, 0.45, 0), wood)
	_part(n, MapBuilder._slab(Vector3(1.9, 0.08, 0.8)), Vector3(0, 0.94, 0), wood.lightened(0.15))
	for x in [-0.85, 0.85]:
		_part(n, MapBuilder._slab(Vector3(0.1, 1.9, 0.1)), Vector3(x, 0.95, -0.3), wood.darkened(0.2))
	for k in 6:  # the striped awning
		_part(n, MapBuilder._slab(Vector3(0.32, 0.06, 0.9)), Vector3(-0.8 + float(k) * 0.32, 1.95, 0.05),
			Color(0.9, 0.2, 0.2) if k % 2 == 0 else Color(0.97, 0.95, 0.9), Vector3(0.2, 0, 0))
	for x in [-0.6, 0.6]:  # crates of fruit in front
		_part(n, MapBuilder._slab(Vector3(0.5, 0.35, 0.4)), Vector3(x, 0.18, 0.55), wood.darkened(0.1))
		for k in 3:
			_part(n, MapBuilder._ball(0.09, 0.18), Vector3(x - 0.12 + float(k) * 0.12, 0.4, 0.55), Color(0.85, 0.2, 0.15))
	for k in 3:
		var fn := Node3D.new()
		fn.position = (stall.fruit[k] as Vector3) - (stall.at as Vector3)
		n.add_child(fn)
		_part(fn, MapBuilder._ball(0.16, 0.3), Vector3.ZERO, [Color(0.9, 0.15, 0.15), Color(1.0, 0.6, 0.1), Color(0.6, 0.85, 0.25)][k])
		_part(fn, MapBuilder._cyl(0.015, 0.02, 0.1, 6), Vector3(0, 0.17, 0), Color(0.4, 0.26, 0.12))
		_nodes["stallfruit%d" % k] = fn
	var box := Node3D.new()  # the honesty box on its post
	box.position = (stall.box as Vector3) - (stall.at as Vector3)
	n.add_child(box)
	_part(box, MapBuilder._slab(Vector3(0.1, 0.8, 0.1)), Vector3(0, 0.4, 0), wood.darkened(0.2))
	_part(box, MapBuilder._slab(Vector3(0.4, 0.3, 0.3)), Vector3(0, 0.95, 0), Color(0.35, 0.22, 0.12))
	_part(box, MapBuilder._slab(Vector3(0.2, 0.02, 0.04)), Vector3(0, 1.11, 0), Color(0.1, 0.08, 0.06))
	_part(box, MapBuilder._cyl(0.06, 0.06, 0.02, 10), Vector3(0, 1.13, 0.06), Color(1.0, 0.8, 0.2), Vector3(0.3, 0, 0), true)
	_words(n, Vector3(0, 2.6, 0), "Fresh fruit - %d coins\nPay at the honesty box (Grab), then take one" % FRUIT_PRICE, 18)


## The Christmas stable: a manger with the newborn King, Mary and Joseph, a star over it, sheep near.
func _nativity(at: Vector3) -> void:
	var n := Node3D.new()
	n.name = "Nativity"
	n.position = at
	add_child(n)
	var wood := Color(0.5, 0.33, 0.18)
	var straw := Color(0.9, 0.78, 0.4)
	for x in [-1.3, 1.3]:
		for z in [-0.9, 0.9]:
			_part(n, MapBuilder._slab(Vector3(0.18, 2.0, 0.18)), Vector3(x, 1.0, z), wood)
	for side in [-1.0, 1.0]:
		_part(n, MapBuilder._slab(Vector3(3.0, 0.12, 1.3)), Vector3(0, 2.25, side * 0.5), straw.darkened(0.2), Vector3(side * 0.45, 0, 0))
	_part(n, MapBuilder._slab(Vector3(2.8, 0.1, 2.0)), Vector3(0, 0.05, 0), straw)
	_part(n, MapBuilder._slab(Vector3(0.8, 0.35, 0.45)), Vector3(0, 0.3, -0.2), wood.lightened(0.1))  # the manger
	_part(n, MapBuilder._slab(Vector3(0.75, 0.08, 0.4)), Vector3(0, 0.5, -0.2), straw)
	_part(n, MapBuilder._ball(0.14, 0.24), Vector3(0, 0.6, -0.2), Color(0.97, 0.95, 0.9))       # swaddled
	_part(n, MapBuilder._ball(0.09, 0.16), Vector3(0.18, 0.64, -0.2), Color(0.95, 0.78, 0.62))  # his face
	var halo := Glow.new(0.9, Color(1.0, 0.9, 0.5), 0.8)
	halo.position = Vector3(0.1, 0.7, -0.2)
	n.add_child(halo)
	for f: Array in [[Vector3(-0.8, 0, -0.3), Color(0.25, 0.4, 0.8), Color(0.95, 0.95, 1.0)],  # Mary
			[Vector3(0.8, 0, -0.3), Color(0.5, 0.35, 0.2), Color(0.75, 0.6, 0.4)]]:           # Joseph
		var p: Vector3 = f[0]
		_part(n, MapBuilder._cyl(0.18, 0.3, 1.0, 10), p + Vector3(0, 0.5, 0), f[1])
		_part(n, MapBuilder._ball(0.15, 0.3), p + Vector3(0, 1.15, 0), Color(0.93, 0.76, 0.6))
		_part(n, MapBuilder._ball(0.18, 0.3, true), p + Vector3(0, 1.2, 0), f[2])
	_part(n, MapBuilder._cyl(0.025, 0.025, 1.4, 6), Vector3(1.05, 0.7, -0.3), wood)  # Joseph's staff
	for k in 2:  # sheep
		var s := Vector3(-1.9 + float(k) * 3.8, 0, 0.6)
		_part(n, MapBuilder._ball(0.3, 0.45), s + Vector3(0, 0.38, 0), Color(0.96, 0.95, 0.92))
		_part(n, MapBuilder._ball(0.12, 0.2), s + Vector3(0.3, 0.45, 0), Color(0.2, 0.18, 0.18))
	var star := Node3D.new()  # the star over it
	star.position = Vector3(0, 4.2, 0)
	n.add_child(star)
	for k in 4:
		_part(star, MapBuilder._slab(Vector3(0.9, 0.12, 0.08)), Vector3.ZERO, Color(1.0, 0.9, 0.4), Vector3(0, 0, PI * 0.25 * k), true)
	var sg := Glow.new(2.4, Color(1.0, 0.88, 0.5), 0.9)
	star.add_child(sg)
	_words(n, Vector3(0, 3.0, 0), "Merry Christmas!\n\"%s\" - %s" % BORN, 20)


func _lamp() -> Node3D:
	var n := Node3D.new()
	var glow := Glow.new(LIGHT_R * 1.5, Color(1.0, 0.88, 0.55), 0.55)
	glow.position = Vector3.UP * 0.6
	n.add_child(glow)
	var lantern := Node3D.new()  # a little lantern over the shoulder
	lantern.position = Vector3(0.3, 1.25, 0)
	n.add_child(lantern)
	_part(lantern, MapBuilder._slab(Vector3(0.16, 0.2, 0.16)), Vector3.ZERO, Color(1.0, 0.92, 0.6), Vector3.ZERO, true)
	_part(lantern, MapBuilder._slab(Vector3(0.2, 0.04, 0.2)), Vector3(0, 0.12, 0), Color(0.3, 0.25, 0.2))
	_part(lantern, MapBuilder._slab(Vector3(0.2, 0.04, 0.2)), Vector3(0, -0.12, 0), Color(0.3, 0.25, 0.2))
	_part(lantern, MapBuilder._cyl(0.05, 0.05, 0.02, 8), Vector3(0, 0.18, 0), Color(0.3, 0.25, 0.2), Vector3(PI * 0.5, 0, 0))
	return n


## A soft round glow (camera-facing, added light, no real light: cheap on a phone).
class Glow extends MeshInstance3D:
	static var _shader: Shader
	static var _dark_shader: Shader

	func _init(size: float, col: Color, strength: float, dark := false) -> void:
		var q := QuadMesh.new()
		q.size = Vector2(size, size)
		mesh = q
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _shader == null:
			_shader = Shader.new()
			_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform vec4 col : source_color = vec4(1.0);
uniform float strength = 0.6;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float k = pow(clamp(1.0 - r, 0.0, 1.0), 2.0) * (0.85 + 0.15 * sin(TIME * 2.0));
	ALBEDO = col.rgb * k * strength;
}
"""
		if dark and _dark_shader == null:  # (a shadow can't be added light: it's laid over, soft-edged)
			_dark_shader = Shader.new()
			_dark_shader.code = _shader.code.replace("blend_add", "blend_mix").replace(
				"ALBEDO = col.rgb * k * strength;", "ALBEDO = col.rgb;\n\tALPHA = clamp(k * strength, 0.0, 1.0);")
		var m := ShaderMaterial.new()
		m.shader = _dark_shader if dark else _shader
		m.set_shader_parameter(&"col", col)
		m.set_shader_parameter(&"strength", strength)
		material_override = m


# ============================================================================
# The Book (pause: Book): your light and dark, the armor, the fruit, the verses found
# ============================================================================

class Book extends MapMenu:
	func title() -> String:
		return "The Book"

	func _rows() -> Array:
		var out: Array = []
		var d: Array = Session.faith_deeds(slot)
		out.append(("%s   Light: %d    Dark: %d" if Session.experimental() else "%s   Good deeds: %d    Sins: %d")
			% [Session.tag_of(slot), int(d[0]), int(d[1])])
		var s := MapFaith.soul(slot)
		var mark := clampi(roundi((s + 1.0) * 0.5 * 20.0), 0, 20)
		if Session.experimental():  # (the scale and burdens: the experimental update's)
			out.append("Dark [%s|%s] Light" % ["-".repeat(mark), "-".repeat(20 - mark)])
		if not Session.experimental():
			out.append("\"God is light, and there is no darkness in him at all.\" - 1 John 1:5")
		elif Session.faith_burdened(slot):
			out.append("A heavy heart: %s" % ("repented - now do something good" if Session.faith_repented(slot)
				else "repent at a chapel, and do something good"))
		else:
			out.append("Walking in the light. Fear not: the light is always greater than the dark.")
		out.append("")
		out.append("The Armor of God  (%d / 6)" % Session.faith_count("armor", 6))
		for a in ARMOR.size():
			out.append(("  %s - %s" % ARMOR[a]) if Session.faith_armor(a) else "  ???")
		out.append("")
		var fruit: Array[String] = []
		for f in FRUITS.size():
			fruit.append(str(FRUITS[f][0]) if Session.faith_bit("fruit", f) else "?")
		out.append("Fruit of the Spirit  (%d / 9):  %s" % [Session.faith_count("fruit", 9), ", ".join(fruit)])
		out.append("")
		var lc := 0
		var dc := 0
		var exp_on := Session.experimental()
		for place: String in (Session.faith.get("realm_coins", {}) as Dictionary):
			lc += Session.realm_coins_found(place, false)
			dc += Session.realm_coins_found(place, true)
		if exp_on:
			out.append("Light coins found: %d     Dark coins found: %d     (three of each in every level)" % [lc, dc])
			out.append("It's %s now: %s" % [Session.clock_text(), "night - the levels are in the Dark, and the shadows are out"
				if Session.is_night() else "day - the levels are in the Light"])
			out.append("")
		out.append("Verse scrolls  (%d / %d)" % [Session.faith_scrolls(), Session.faith_scrolls_all()])
		var told := {}  # (the same verse can be on two of them: once is enough here)
		var paths := MapScreen.LAYOUT.keys().slice(0, Session.WORLDS.size())
		for i in paths.size():
			for k in Session.ISLE_SCROLLS:
				if Session.faith_scroll(str(paths[i]), k):
					told[Scripture.line(MapFaith.scroll_verse(MapFaith.isle_scroll(i, k)))] = true
		for l in Session.LEVELS:
			for k in Session.LEVEL_SCROLLS:
				if Session.faith_scroll(l, k):
					told[Scripture.line(MapFaith.level_verse(l, k + 1))] = true
		for v: String in told:
			out.append("  " + v)
		out.append("")
		out.append("Scripture quotations: Holy Bible, New Living Translation, Catholic Edition (Tyndale).")
		return out

	func lines() -> Array:
		return _rows()

	func selected() -> int:
		return sel

	func step(f: InputFrame) -> bool:
		if _back(f) or _confirm(f):
			MapMenus.sfx(&"ui_back")
			return true
		var dy := _vertical(f)
		if dy != 0:
			sel = clampi(sel + dy, 0, _rows().size() - 1)
			MapMenus.sfx(&"ui_move")
		return false
