class_name MapVisitors extends RefCounted

## The islands' visitors: some days a golden runaway is out on an island (a pet all in gold that bolts when you come near:
## run it down, together is easier, and everyone's paid), or the travelling shopkeeper has set up their cart somewhere with
## a few things at half price. Which islands and where comes from the day (Goals.day, the host's), so every machine has
## the same, somewhere new each day. Nothing's lost by missing one: they'll be round again.
## The runaway is part of the simulation (plain sums, in WorldMap's state); how it looks isn't.

const SPOOK := 5.0           # it bolts when somebody's this near
const CALM := 9.0            # ...till they're this far again
const TOUCH := 1.0
const PUFF_RUN := 3.2        # seconds it can keep running...
const PUFF_REST := 1.5       # ...before it stops for breath: that's when it's caught
const LEASH := 26.0          # it never goes further than this from where it was
const PAY := 40
const SHOP_REACH := 2.4
const STEP_UP := 0.8         # the steps it'll run up or down at once
const TURNS: Array[float] = [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2, PI]

var world: Node
var map: MapData
var island := -1
var runaway := {}            # {at, home, dir, puff, rest, scared, wander, t}: {} none here today
var shop_at := Vector3.INF   # INF: no cart here today
var _node: Node3D
var _model: BossModel
var _sprite: Sprite3D
var _glint := 0.0
var _keeper: BossModel
var _keeper_node: Node3D
var _words: SpeechBubble
var _told := false


## Which islands have what today: {runaway: [two], shop: one} (island numbers, 0-7).
static func today() -> Dictionary:
	if Goals.day == "":
		return {runaway = [], shop = -1}
	var h := absi(("visitors" + Goals.day).hash())
	var n := Session.WORLDS.size()
	var a := h % n
	var b := (a + 1 + h / 11 % (n - 1)) % n
	var c := (h / 101) % n
	while c == a or c == b:
		c = (c + 1) % n
	return {runaway = [a, b], shop = c}


func _init(p_world: Node, p_map: MapData, p_island: int) -> void:
	world = p_world
	map = p_map
	island = p_island
	if island < 0:
		return
	var on := today()
	if (on.runaway as Array).has(island) and not Goals.met.has(island):
		var at := spot(1)
		if at != Vector3.INF:
			runaway = {at = at, home = at, dir = Vector3(1, 0, 0), puff = PUFF_RUN, rest = 0.0, scared = false, wander = 1.0, t = 0.0}
			_make_runaway()
	if int(on.shop) == island:
		shop_at = spot(2)
		if shop_at != Vector3.INF:
			_make_shop()


## Somewhere open and level by one of the island's places, a new one each day (`salt`: each visitor's own).
func spot(salt: int, tries := 3000) -> Vector3:
	var places: Array[Vector2i] = []
	for n in map.nodes:
		places.append(map.node_cell(n))
	if places.is_empty():
		return Vector3.INF
	var h := absi(("%s|%d|%s" % [Goals.day, salt, map.path]).hash())
	var spare := Vector3.INF  # (under a tree, if there's nowhere better)
	for k in tries:
		h = (h * 1103515245 + 12345) & 0x7fffffff
		var by := places[(h >> 8) % places.size()]
		h = (h * 1103515245 + 12345) & 0x7fffffff
		var c := by + Vector2i((h >> 8) % 41 - 20, (h >> 16) % 41 - 20)
		if _open(c, places) and _walk(by, c):
			if _in_the_clear(c):
				return map.cell_top(c)
			if spare == Vector3.INF:
				spare = map.cell_top(c)
	return spare


## Nothing big standing on or by it (a tree's branches reach three cells; what lies on the ground doesn't matter).
func _in_the_clear(c: Vector2i) -> bool:
	for p: Dictionary in map.props:
		var kind := str(p.get("type", ""))
		var reach := 3 if kind in ["tree", "palm", "pine", "grove_tree", "world_tree", "coop"] else 0 if kind in ["flower", "coin", "decor"] else 1
		if reach > 0 and maxi(absi(int(p.cell[0]) - c.x), absi(int(p.cell[1]) - c.y)) <= reach:
			return false
	return true


## Can you just walk from `a` to `b`? (Straight across: land all the way, no cliff between.)
func _walk(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	var was := map.level_at(a.x, a.y)
	for i in range(1, n + 1):
		var c := Vector2i(a.x + roundi(float((b.x - a.x) * i) / n), a.y + roundi(float((b.y - a.y) * i) / n))
		var l := map.level_at(c.x, c.y)
		if not map.has_land(c.x, c.y) or map.is_pool(c.x, c.y) or absf(l - was) > STEP_UP:
			return false
		was = l
	return true


## Fairly level ground all round, away from any place or thing.
func _open(c: Vector2i, places: Array[Vector2i]) -> bool:
	var l := map.level_at(c.x, c.y)
	for z in range(-1, 2):
		for x in range(-1, 2):
			if not map.has_land(c.x + x, c.y + z) or map.is_pool(c.x + x, c.y + z) or absf(map.level_at(c.x + x, c.y + z) - l) > 0.5:
				return false
	for p in places:
		if (p - c).length_squared() < 16:
			return false
	for e: Dictionary in map.entities:
		var at: Variant = e.get("cell", null)
		var d := Vector2i(int(at[0]), int(at[1])) - c if at is Array and (at as Array).size() >= 2 else Vector2i(int(e.get("x", -99)), int(e.get("z", -99))) - c
		if d.length_squared() < 6:
			return false
	return true


func state_values() -> PackedFloat64Array:
	if runaway.is_empty():
		return PackedFloat64Array([0.0])
	return PackedFloat64Array([1.0, runaway.at.x, runaway.at.y, runaway.at.z, runaway.dir.x, runaway.dir.z, runaway.puff, runaway.rest,
		int(runaway.scared), runaway.wander])


## Before the players move: Grab at the cart opens its shop (and is used up), then the runaway's step.
func tick(dt: float) -> void:
	if shop_at != Vector3.INF:
		for p: MapPlayer in world.players:
			if p.input.just(InputFrame.GRAB) and p.carried == null and p.carrier == null and not p.bubble and not p.out \
					and _flat(p.global_position, shop_at) < SHOP_REACH and absf(p.global_position.y - MapPlayer.FEET - shop_at.y) < 1.6 \
					and not world._own.is_open(p.slot):
				p.input.pressed &= ~InputFrame.GRAB
				world._own.open(Wares.new(world, p.slot))
	if not runaway.is_empty():
		_run(dt)


static func _flat(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return sqrt(dx * dx + dz * dz)


func _run(dt: float) -> void:
	var r := runaway
	r.t = float(r.t) + dt
	var near: MapPlayer = null
	var best := INF
	for p: MapPlayer in world.players:
		if p.bubble or p.out:
			continue
		var d := _flat(p.global_position, r.at)
		if d < best:
			best = d
			near = p
		if d < TOUCH and absf(p.global_position.y - MapPlayer.FEET - (r.at as Vector3).y) < 1.5:
			_caught(p)
			return
	r.scared = near != null and best < (CALM if bool(r.scared) else SPOOK)
	r.rest = maxf(float(r.rest) - dt, 0.0)
	if float(r.rest) > 0.0:
		return  # (out of breath)
	if bool(r.scared):
		var away := (r.at as Vector3) - near.global_position
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.0001 else Vector3(1, 0, 0)
		if _flat(r.at, r.home) > LEASH:  # (round the back of them, toward home)
			var home := (r.home as Vector3) - (r.at as Vector3)
			home.y = 0.0
			away = (away + home.normalized() * 1.5).normalized()
		_go(away, MapPlayer.RUN * 0.92 * dt)
		r.puff = float(r.puff) - dt
		if float(r.puff) <= 0.0:
			r.puff = PUFF_RUN
			r.rest = PUFF_REST
			Sfx.play(&"bubble", r.at, 1.5)
		return
	r.puff = minf(float(r.puff) + dt * 0.5, PUFF_RUN)
	r.wander = float(r.wander) - dt  # (pottering about: a few steps, a stop, another way)
	if float(r.wander) < -1.6:
		var h := absi(hash(Vector2i(int(world.tick), 7919)))
		r.wander = 1.0 + float(h % 100) * 0.01
		var a := float((h / 100) % 628) * 0.01
		r.dir = Vector3(DetMath.cos(a), 0.0, DetMath.sin(a))
	elif float(r.wander) < 0.0:
		_go(r.dir, 1.3 * dt)


## `step` along `dir`, or the nearest way to it that's open: never into water, a building or up a cliff.
func _go(dir: Vector3, step: float) -> void:
	var r := runaway
	for t in TURNS:
		var c := DetMath.cos(t)
		var s := DetMath.sin(t)
		var d := Vector3(dir.x * c - dir.z * s, 0.0, dir.x * s + dir.z * c)
		var ahead := (r.at as Vector3) + d * (step + 0.7)
		if not _free(ahead) or not _free((r.at as Vector3) + d * step):
			continue
		r.dir = d
		r.at = (r.at as Vector3) + d * step
		r.at.y = ground_y(r.at)
		return


func _free(at: Vector3) -> bool:
	var c := map.cell_of(at)
	if not map.has_land(c.x, c.y) or map.is_pool(c.x, c.y):
		return false
	var here := map.cell_of(runaway.at)
	if absf(map.level_at(c.x, c.y) - map.level_at(here.x, here.y)) > STEP_UP:
		return false
	for n in _places():
		if _flat(at, n) < 2.6:
			return false
	return true


var _centres: Array[Vector3] = []

func _places() -> Array[Vector3]:
	if _centres.is_empty():
		for n in map.nodes:
			_centres.append(map.cell_top(map.node_cell(n)))
	return _centres


func ground_y(at: Vector3) -> float:
	var c := map.cell_of(at)
	var k := map.corners(c.x, c.y)
	var u := at.x / MapData.CELL - c.x
	var v := at.z / MapData.CELL - c.y
	return lerpf(lerpf(k[0], k[1], u), lerpf(k[3], k[2], u), v) * MapData.STEP


func _caught(p: MapPlayer) -> void:
	var at: Vector3 = runaway.at
	runaway = {}
	Goals.meet(island)
	for e in Session.roster:
		if not BotBrain.is_bot(int(e.get("device", 0))):
			Session.add_coins(int(e.slot), PAY)
	Session.save_economy()
	Achievements.add("runaways")
	Sfx.play(&"secret", at)
	Vfx.spawn("firework_a", at + Vector3(0, 1.0, 0))
	Vfx.spawn("sparkle", at + Vector3(0, 0.6, 0), -1, {scale = 1.4})
	world.hud.flash("%s caught the golden runaway!  %d coins for everyone" % [Session.tag_of(p.slot), PAY], 3.5, Hud.pet_icon(Followers.hidden_of_world(island)), Hud.GOOD)
	if _node != null:
		_node.queue_free()
		_node = null


# --- How they look (presentation only) ---------------------------------------------------

func _make_runaway() -> void:
	var v := Followers.hidden_of_world(island)
	_node = Node3D.new()
	_node.name = "Runaway"
	_node.position = runaway.at
	world.add_child(_node)
	if Styles.models("pets") and BossModel.has_model("pet_%d" % v):
		_model = BossModel.new("pet_%d" % v)
		_model.scale *= MapFollowers.SIZE * 0.95
		_node.add_child(_model)
		_model.set_coat(PetGrowth.Stage.GOLDEN)
	else:
		_sprite = Sprite3D.new()
		_sprite.modulate = Color(1.0, 0.82, 0.42)
		_sprite.texture = Art.icon("sprout_v%d" % v)
		_sprite.pixel_size = 0.026
		_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_sprite.position.y = 0.5
		_node.add_child(_sprite)


## The cart: a striped awning on posts over a counter with wares on it, and the shopkeeper beside it.
func _make_shop() -> void:
	_keeper_node = Node3D.new()
	_keeper_node.name = "TravellingShop"
	_keeper_node.position = shop_at
	world.add_child(_keeper_node)
	var wood := BossModel.material(Color("#9a6238"), false, false, BossModel.Tone.NORMAL, {"accent": Color("#5a3618"), "pattern": 1, "cell": 5.0})
	var dark := BossModel.material(Color("#6a3f22"), false, false, BossModel.Tone.NORMAL, {"accent": Color("#3a2010"), "pattern": 1, "cell": 7.0})
	var cloth := [BossModel.material(Color("#c8452f"), false, false, BossModel.Tone.NORMAL, {"accent": Color("#8a2418"), "pattern": 4, "cell": 10.0}),
		BossModel.material(Color("#f2e2b8"), false, false, BossModel.Tone.NORMAL, {"accent": Color("#cdb27a"), "pattern": 4, "cell": 10.0})]
	var back := Vector3(0, 0, -0.9)
	_box(Vector3(2.3, 0.75, 0.8), back + Vector3(0, 0.62, 0), wood)
	_box(Vector3(2.5, 0.1, 0.96), back + Vector3(0, 1.03, 0), dark)
	for x: float in [-1.1, 1.1]:
		for z: float in [-0.36, 0.36]:
			_round(0.05, 1.5, back + Vector3(x, 1.75, z), dark)
		var wheel := _round(0.42, 0.12, back + Vector3(x * 1.13, 0.42, 0.1), dark)
		wheel.rotation.z = PI * 0.5
		var hub := _round(0.12, 0.2, back + Vector3(x * 1.13, 0.42, 0.1), wood)
		hub.rotation.z = PI * 0.5
	for i in 7:  # the awning: strips, sloping to the front
		var strip := _box(Vector3(0.38, 0.07, 1.35), back + Vector3(-1.14 + i * 0.38, 2.55, 0.1), cloth[i % 2])
		strip.rotation.x = 0.26
		var frill := _round(0.19, 0.07, back + Vector3(-1.14 + i * 0.38, 2.34, 0.76), cloth[i % 2])
		frill.rotation.x = PI * 0.5
	var stock := Wares.stock()
	var shown := 0
	for it: Array in stock:  # (what's for sale, on the counter)
		var tex: Texture2D = null
		match str(it[0]):
			"power": tex = PowerLooks.icon(str(it[1]))
			"hat": tex = Hats.texture(Hats.index_of(str(it[1])))
		if tex != null and shown < 4:
			var s := Sprite3D.new()
			s.texture = tex
			s.pixel_size = 0.5 / maxf(tex.get_width(), 1.0)
			s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			s.position = back + Vector3(-0.8 + shown * 0.54, 1.34, 0.15)
			_keeper_node.add_child(s)
			shown += 1
	if BossModel.has_model("guide_mole"):
		_keeper = BossModel.new("guide_mole")
		_keeper.position = Vector3(1.0, 0, 0.25)
		_keeper_node.add_child(_keeper)
	_words = SpeechBubble.new("I've come a long way today!\nEverything's half price.\nGrab: see what I've got")
	_words.position = Vector3(1.0, SpeechBubble.HEAD, 0.25)
	_words.no_depth_test = true  # (over the awning, not behind it)
	_words.render_priority = 6
	_words.visible = false
	_keeper_node.add_child(_words)


func _box(size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = mat
	m.mesh = b
	m.position = at
	_keeper_node.add_child(m)
	return m


func _round(r: float, h: float, at: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 20
	c.rings = 1
	c.material = mat
	m.mesh = c
	m.position = at
	_keeper_node.add_child(m)
	return m


## Each frame.
func present(delta: float) -> void:
	if _node != null and not runaway.is_empty():
		var at: Vector3 = runaway.at
		var moving := (at - _node.position).length_squared() > 0.000004
		_node.position = _node.position.lerp(at, 1.0 - exp(-18.0 * delta))
		var hop := absf(sin(float(runaway.t) * 13.0)) * 0.22 if moving else 0.0
		if _model != null:
			_model.play("run" if moving else "idle", delta)
			_model.face(runaway.dir, delta)
			_model.position.y = hop
		elif _sprite != null:
			_sprite.position.y = 0.5 + hop
		_glint -= delta
		if _glint <= 0.0:
			_glint = 0.35
			Vfx.spawn("sparkle", _node.position + Vector3(0, 0.6, 0), -1, {scale = 0.5})
	if _keeper_node != null:
		var close := false
		var to := Vector3(0, 0, 1)
		for p: MapPlayer in world.players:
			var d := _flat(p.global_position, shop_at)
			if d < 4.0:
				close = true
				to = p.global_position - _keeper_node.position
		_words.visible = close
		if _keeper != null:
			_keeper.play("talk" if close else "idle", delta)
			_keeper.face(to, delta * 0.5)
	if not _told and world.hud != null and island >= 0:
		_told = true  # (once, as you arrive)
		var left: Array[String] = []
		for i in 3 if Goals.day != "" else 0:
			var g: Array = Goals.today()[i]
			if int(Goals.daily[i]) < int(g[1]):
				left.append(str(g[2]))
		if not left.is_empty():
			world.hud.flash("Today: " + ",  ".join(left), 6.0, Hud.coin_icon(), Color(1.0, 0.82, 0.3))
		if not runaway.is_empty():
			world.hud.flash("A golden runaway is loose on this island today. Run it down together!", 5.0, Hud.pet_icon(Followers.hidden_of_world(island)), Color(1.0, 0.82, 0.3))
		if shop_at != Vector3.INF:
			world.hud.flash("The travelling shopkeeper is on this island today!", 5.0, Hud.coin_icon(), Color(1.0, 0.82, 0.3))


## The travelling shopkeeper's wares: a few hats, costumes, trails and power-ups, other ones each day, at half price.
class Wares extends MapMenus.Shop:
	static func stock() -> Array:
		var h := absi(("wares" + Goals.day).hash())
		var hats: Array = []
		for i in Hats.count():
			if not Hats.found_only(i) and MapMenus.RARE_HATS.has(Hats.id_of(i)):
				hats.append(["hat", Hats.id_of(i), Hats.name_of(i), int(MapMenus.RARE_HATS[Hats.id_of(i)])])
		var costumes: Array = []
		for c in Costumes.ids():
			if Achievements.gives("costume", c).is_empty():
				costumes.append(["costume", c, Costumes.name_of(c), Costumes.price_of(c)])
		var trails: Array = []
		for t in MapMenus.TRAILS:
			if Achievements.gives("trail", t).is_empty():
				trails.append(["trail", t, MapMenus.TRAILS[t][0], MapMenus.TRAILS[t][1]])
		var powers: Array = []
		for k in MapMenus.POWER_PRICES:
			powers.append(["power", k, MapMenus.power_name(k), MapMenus.POWER_PRICES[k]])
		var out: Array = []
		for set_: Array in [[powers, 2], [hats, 2], [costumes, 2], [trails, 2]]:
			var from: Array = set_[0]
			for n in mini(int(set_[1]), from.size()):
				h = (h * 1103515245 + 12345) & 0x7fffffff
				var it: Array = (from.pop_at((h >> 8) % from.size()) as Array).duplicate()
				it[3] = maxi(int(it[3]) / 2, 5)
				out.append(it)
		return out

	func _build() -> void:
		_category_ids.clear()
		_category_items.clear()
		var wearable := Session.hats_for(slot, true)
		var items := stock().filter(func(it: Array) -> bool: return it[0] != "hat" or not wearable.has(Hats.index_of(str(it[1]))))
		_add_category("Today only", "today", items)
		_category = 0
		_clamp_selection()

	func title() -> String:
		return "Travelling shop"

	func step(f: InputFrame) -> bool:
		var had := Session.coins_of(slot)
		var done := super.step(f)
		if Session.coins_of(slot) < had:
			Achievements.add("wares")
		return done
