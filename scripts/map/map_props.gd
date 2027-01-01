class_name MapProps extends Node3D

## The world map's friends and props as 3D models (PropModels, built by BossModel), standing where their
## billboards do: the guides (each in its own skin), the helper, a caged sprout (the cage, and the sprout
## inside it), signs and mounts (each its world's kind). With the "models" setting (RigModel.wanted()); the
## billboards stay as the fallback and far away. Presentation only: MapThings runs what they do (talking,
## helping, being rescued) and nothing here touches the simulation.

const TYPES := ["guide", "helper", "captive", "sign", "mount", "spring", "bumper", "fan", "geyser", "checkpoint", "goal",
	"goal_interact", "saw", "cannon", "spike_trap", "item_box", "seed"]
## The level pieces among them: Graphics' "Everything else" (3D: these models; ink / pixel: the billboards).
const PIECES := ["spring", "bumper", "fan", "geyser", "checkpoint", "goal", "goal_interact", "saw", "cannon", "spike_trap"]
## Pieces that are a row of cells (`w` east from their cell): a model on each.
const ROWS := ["fan", "spike_trap"]
## Mount.KINDS (mount.gd has no class name): each world theme's own mount.
const MOUNT_KINDS := {"meadow": "lizard", "cave": "lizard", "snow": "yak", "castle": "yak", "haunt": "bat", "manor": "bat",
	"west": "horse", "pirate": "turtle", "desert": "camel", "alien": "saucer"}
const MODEL_FAR := 34.0          # past this far from the camera, the billboard (MapEnemies.MODEL_FAR)
const NOTICE := 3.0              # a guide, the helper, a mount or a caged sprout turns to look at a player this close
const LOOK := 14.0               # ...and from this far off, it looks round at the nearest one
const SPRITE_UP := 0.65          # (MapBuilder stands the billboards this far above the ground)
const SEED_HOVER := 0.22         # a seed's model floats this far over the ground (its billboard: SPRITE_UP)
const ITEM_SIZE := 0.75          # an item box's power-up model: this big across its longest side (world units)

var world: Node
var models_on := false
var props: Array[Dictionary] = []  # {node, type, top, key, pet, model, pet_model, thing, inter, entity, extra}


func _init(p_world: Node) -> void:
	name = "MapProps"
	world = p_world


## A mount entity's kind: its own, or its world's.
static func mount_kind(entity: Dictionary, theme: String) -> String:
	var kind := str(entity.get("kind", ""))
	if kind in MOUNT_KINDS.values():
		return kind
	return str(MOUNT_KINDS.get(theme, "lizard"))


## Which sprout waits in a cage: its own pick, or one chosen by where the cage is (Captive's rule).
static func captive_variant(entity: Dictionary, cell: Vector2i) -> int:
	var pick := int(entity.get("sprout", -1))
	if pick >= 0 and pick < Followers.VARIANTS:
		return pick
	return posmod(cell.x * 7 + cell.y * 3, Followers.CAGE_VARIANTS)


## The model of the power-up `kind`: its gear (the fire flower, the spring shoes...), else its own (the
## star), "" for one with neither (the billboard stays).
static func power_key(kind: String) -> String:
	if PowerLooks.GEAR.has(kind):
		return str(PowerLooks.GEAR[kind][0])
	if PowerLooks.ICON_MODELS.has(kind):  # (the triple jump's feathers)
		return str(PowerLooks.ICON_MODELS[kind])
	return "power_" + kind if BossModel.has_model("power_" + kind) else ""


## The model a prop wears.
static func model_key(type: String, entity: Dictionary, theme: String) -> String:
	match type:
		"item_box":
			return ""  # (whichever power-up it holds now: _item_key)
		"guide":
			var k := "guide_" + str(entity.get("skin", "green"))
			return k if BossModel.has_model(k) else "guide_green"
		"mount":
			return "mount_" + mount_kind(entity, theme)
		"captive":
			return "cage"
		"goal_interact":
			return "goal"
		"seed":  # (its island's own: SeedModels)
			return "seed_" + SeedModels.kind_for_theme(theme)  # (MapBuilder's pick, by island, wins: add_from)
	return type


## From MapBuilder's list: {node, type, top, entity, cell}; `things` finds what MapThings runs for each (by node).
func add_from(built: Array, theme: String, things: MapThings) -> void:
	var by_node := {}
	if things != null:
		for th: Dictionary in things.things:
			by_node[th.node] = th
	var inter_by_node := {}  # (springs, bumpers, fans, geysers: the world map's own timers)
	var inters: Variant = world.get("_interactives") if world != null else null
	if inters is Array:
		for it: Dictionary in inters:
			inter_by_node[it.node] = it
	for b: Dictionary in built:
		var e: Dictionary = b.entity
		var key := model_key(str(b.type), e, theme)
		if (b.node as Node).has_meta(&"seed_kind"):
			key = "seed_" + str((b.node as Node).get_meta(&"seed_kind"))
		var pr := {"node": b.node, "type": str(b.type), "top": b.top, "key": key,
			"pet": captive_variant(e, b.cell) if b.type == "captive" else -1, "model": null, "pet_model": null,
			"thing": by_node.get(b.node, {}), "inter": inter_by_node.get(b.node, {}), "entity": e, "extra": [], "last": b.top}
		props.append(pr)
		if models_on and wants_model(pr):
			_attach(pr)


## Models, or back to the billboards (Settings, or RigModel.watch finding this machine slow).
func set_models(on: bool) -> void:
	models_on = on
	for pr in props:
		var want := on and wants_model(pr)
		if pr.model != null and int(pr.pet) >= 0 and (pr.pet_model != null) != Styles.models("pets"):
			_detach(pr)  # (the caged sprout's style changed: made again)
		if want and pr.model == null:
			_attach(pr)
		elif not want and pr.model != null:
			_detach(pr)


## A mount is a pet's part (Pets & mounts style); the rest (guides, the helper, a cage, a sign) follow the 3D
## models switch.
static func wants_model(pr: Dictionary) -> bool:
	if str(pr.type) == "heart":
		return false  # (its crystal is built with it: Rainbow.heart)
	if str(pr.type) == "item_box":
		return Styles.models("items") and _item_key(pr) != ""
	if str(pr.type) == "seed":
		return Styles.models("items")
	if str(pr.type) in PIECES:
		return Styles.models("everything")  # (not a part: Everything else's style)
	return Styles.models("pets") if str(pr.type) == "mount" else true


## An item box's power-up now ("" in a party game: those keep the box).
static func _item_key(pr: Dictionary) -> String:
	var th: Dictionary = pr.thing
	if th.is_empty():
		return ""
	return power_key(MapThings.item_kind(th))


func _attach(pr: Dictionary) -> void:
	pr["far"] = false  # (a new model: looked at the very next frame)
	var node: Node3D = pr.node
	if not is_instance_valid(node):
		return
	if str(pr.type) == "item_box":
		_attach_power(pr)
		return
	var holder: Node = node.get_parent() if node.get_parent() != null else self
	var m := BossModel.new(str(pr.key))
	m.fade_with_distance()
	holder.add_child(m)
	m.position = _spot(pr)
	pr.model = m
	if str(pr.type) in ROWS:  # (one model a cell, along its row)
		var w := clampi(int((pr.entity as Dictionary).get("w", 1 if pr.type == "spike_trap" else 2)), 1, 16)
		for i in range(1, w):
			var x := BossModel.new(str(pr.key))
			x.fade_with_distance()
			holder.add_child(x)
			x.position = (m.position as Vector3) + Vector3(i * MapData.CELL, 0, 0)
			(pr.extra as Array).append(x)
	match str(pr.type):
		"sign", "captive", "spring", "bumper", "fan", "geyser", "spike_trap":
			m.face_now(Vector3(0, 0, 1))  # (square on to the camera)
		"saw":
			m.face_now(Vector3(1, 0, 0))  # (the blade's face toward the camera)
		"checkpoint", "goal", "goal_interact":
			m.face_now(Vector3(0, 0, 1))  # (the flag out to the side and the cross's arms across, seen from the camera)
		"mount":
			m.face_now(Vector3(1, 0, 0.7))  # (a three-quarter view: its side and its face)
		_:
			m.face_now(Vector3(0.4, 0, 1))
	if int(pr.pet) >= 0 and Styles.models("pets"):  # (the sprout in the cage: the pets' style)
		var pm := BossModel.new("pet_%d" % int(pr.pet))
		pm.fade_with_distance()
		holder.add_child(pm)
		pm.position = (pr.top as Vector3) + Vector3(0, 0.055, 0)
		pm.face_now(Vector3(0.4, 0, 1))
		# (filling the cage: half its height, well inside its bars; each model's own scale is its size in the world)
		var cage := _bounds(m)
		var pet := _bounds(pm)
		var cs := m.scale.x
		var ps := pm.scale.x
		if pet.size.y > 0.001 and cage.size.y > 0.001:
			var fit := minf(cage.size.y * cs * 0.5 / (pet.size.y * ps),
				cage.size.x * cs * 0.5 / (maxf(maxf(pet.size.x, pet.size.z), 0.001) * ps))
			fit = clampf(fit, 1.0, 4.0)
			pm.scale = Vector3.ONE * ps * fit
			pm.position.y += cage.size.y * cs * 0.09 - pet.position.y * ps * fit  # (stood on the cage's floor plate)
		pr.pet_model = pm
		for c in node.get_children():  # (the billboard's sprout goes with the billboard)
			if c is Sprite3D:
				(c as Sprite3D).layers = 0
	node.layers = 0


## An item box's power-up as its model: on a turning holder (sparkles round it), sized to ITEM_SIZE and
## centred on the billboard's middle, whatever way up its gear is built.
func _attach_power(pr: Dictionary) -> void:
	var node: Node3D = pr.node
	MapThings.item_picture(pr.thing)  # (its far-off picture: the same power-up, the same size)
	var holder: Node = node.get_parent() if node.get_parent() != null else self
	var spin := Node3D.new()
	spin.name = "PowerSpin"
	holder.add_child(spin)
	spin.position = node.position
	var key := _item_key(pr)
	var m := BossModel.new(key)
	m.fade_with_distance()
	spin.add_child(m)
	var box := _bounds(m)  # (in the model's own units: its scale is set over them here)
	var k := ITEM_SIZE / maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.001))
	m.scale = Vector3.ONE * k
	m.position = -box.get_center() * k
	Vfx.ambient(spin, "secret_hat")  # (a twinkle: something to grab)
	pr.model = m
	pr.shows = key
	(pr.extra as Array).append(spin)
	node.layers = 0


## A model's size and middle, in its own space (its meshes, as built).
static func _bounds(m: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi: Node in m.find_children("*", "MeshInstance3D", true, false):
		var tr := Transform3D.IDENTITY  # (its place under the model, parent by parent: no tree needed)
		var n: Node = mi
		while n != null and n != m:
			if n is Node3D:
				tr = (n as Node3D).transform * tr
			n = n.get_parent()
		var b: AABB = tr * (mi as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out if not first else AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)


## Where a prop's model stands: its cell, or for a spike trap its row's first cell.
func _spot(pr: Dictionary) -> Vector3:
	if str(pr.type) == "spike_trap":
		var w := clampi(int((pr.entity as Dictionary).get("w", 1)), 1, 16)
		var at: Vector3 = (pr.thing as Dictionary).get("home", pr.top)
		return at - Vector3((w - 1) * MapData.CELL * 0.5, 0, 0)
	return pr.top


func _detach(pr: Dictionary) -> void:
	for k in ["model", "pet_model"]:
		if pr[k] != null and is_instance_valid(pr[k]):
			(pr[k] as Node3D).queue_free()
		pr[k] = null
	for x: Node3D in pr.get("extra", []):
		if is_instance_valid(x):
			x.queue_free()
	(pr.extra as Array).clear()
	if is_instance_valid(pr.node):
		Styles.fade_sprite(pr.node, 1.0)
		for c in (pr.node as Node3D).get_children():
			if c is Sprite3D:
				Styles.fade_sprite(c, 1.0)


const FAR_EVERY := 6   # a prop too far off for its model: looked at again this often (frames)
const PROP_SIZE := 3.5  # as far as any prop's model reaches from where it stands (world units)


## Each frame: posed and turned (toward a player close by, else the camera), the billboard far away.
func present(delta: float) -> void:
	_keepers(delta)
	if not models_on:
		return
	var vp: Viewport = world.get_viewport() if world != null and world.is_inside_tree() else null
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	var views: Array = world.call(&"view_cameras") if cam != null and world.has_method(&"view_cameras") else []
	var turn := Engine.get_process_frames()
	for pr in props:
		turn += 1
		if pr.get("far", false) and turn % FAR_EVERY != 0:
			continue  # (only its flat picture's drawn out there: they take turns to see if you've come nearer)
		var m: BossModel = pr.model
		var node: Node3D = pr.node
		if m == null or not is_instance_valid(node):
			continue
		var pm: BossModel = pr.pet_model
		var gone := not node.visible  # (a rescued sprout's cage, broken)
		if str(pr.type) == "captive" and gone != bool(pr.get("broke", true)):  # (taken before this visit: no burst)
			if gone and not bool(pr.get("broke", true)) and m.visible:
				CageBreak.burst(m, (node.get_parent() if node.get_parent() != null else self))
			pr["broke"] = gone
		var k := Styles.model_blend(Styles.swap_distance(cam, m.global_position)) if cam != null else 0.0
		var far := k >= 1.0
		if node is SpriteBase3D:
			Styles.fade_sprite(node, k)  # (fading in as the model dissolves away)
		else:
			node.layers = 1 if k > 0.0 else 0
		m.visible = not gone and not far
		pr["far"] = far
		m.set_swap(k)
		if pm != null:
			pm.visible = m.visible
			for c in node.get_children():
				if c is Sprite3D:
					Styles.fade_sprite(c, k)
		if not m.visible:
			continue
		m.unseen = MapSplit.unseen(views, m.global_position, PROP_SIZE)
		if pm != null:
			pm.unseen = m.unseen
		var th: Dictionary = pr.thing
		var near := _nearest(m.global_position)
		var seen := _nearest_far(m.global_position, LOOK)  # (looking round at them from further off than it'd speak)
		var to_cam := (cam.global_position - m.global_position) if cam != null else Vector3(0, 0, 1)
		match str(pr.type):
			"guide":
				var label: Node3D = th.get("label")  # (its SpeechBubble)
				m.play("talk" if label != null and label.visible else "idle", delta)
				m.face(seen - m.global_position if seen != Vector3.INF else to_cam, delta * 0.4)
			"helper":
				m.play("cheer" if bool(th.get("on", false)) else "idle", delta)
				m.face(seen - m.global_position if seen != Vector3.INF else to_cam, delta * 0.4)
			"mount":
				m.play("walk" if bool(pr.get("walking", false)) else "idle", delta)
				if seen != Vector3.INF and not bool(pr.get("walking", false)):
					m.face(seen - m.global_position, delta * 0.25)
			"spring":
				m.play("boing" if float((pr.inter as Dictionary).get("cooldown", 0.0)) > 0.0 else "idle", delta)
			"bumper":
				m.play("hit" if float((pr.inter as Dictionary).get("cooldown", 0.0)) > 0.0 else "idle", delta)
			"geyser":
				var it: Dictionary = pr.inter
				var blast := float(it.get("active", 0.0)) > 0.0
				m.play("blast" if blast else ("rumble" if float(it.get("timer", 9.0)) < 0.6 else "idle"), delta)
			"checkpoint":
				var on := bool(th.get("on", false))
				m.play("on" if on else "idle", delta)
				m.set_tone(BossModel.Tone.NORMAL if on else BossModel.Tone.PALE)
			"item_box":  # (bobbing with its billboard, turning; gone while it comes back, then the next power-up)
				if _item_key(pr) != str(pr.get("shows", "")):
					_detach(pr)
					if wants_model(pr):
						_attach(pr)
					continue
				var spin: Node3D = (pr.extra as Array)[0] if not (pr.extra as Array).is_empty() else null
				if spin != null:
					spin.position = node.position
					spin.rotation.y = wrapf(spin.rotation.y + delta * 1.6, -PI, PI)
					spin.visible = m.visible
				m.play("idle", delta)
			"seed":  # (hovering over its spot, turning slowly and bobbing, as an island's crown does)
				var t := float(pr.get("spin", 0.0)) + delta
				pr["spin"] = t
				m.position = (pr.top as Vector3) + Vector3(0, SEED_HOVER + sin(t * 3.5) * 0.07, 0)
				m.rotation.y = wrapf(m.rotation.y + delta * 1.9, -PI, PI)
				m.play("idle", delta)
			"saw":
				m.position = (th.get("at", pr.top) as Vector3) + Vector3(0, 0.25, 0)  # (along its path, face on to you)
				m.play("idle", delta)
			"cannon":
				m.play("idle", delta)
				if near != Vector3.INF or _nearest_far(m.global_position, 14.0) != Vector3.INF:
					var aim := near if near != Vector3.INF else _nearest_far(m.global_position, 14.0)
					m.face(aim - m.global_position, delta * 1.5)
			"spike_trap":
				var e: Dictionary = pr.entity
				var st := SpikeTrapRule.state_at(float(th.get("t", 0.0)), float(e.get("period", 0.0)), float(e.get("up", 1.2)), float(e.get("offset", 0.0)))
				var anim := "idle" if st == 2 else ("warn" if st == 1 else "down")
				m.play(anim, delta)
				for x: BossModel in pr.extra:
					x.visible = m.visible
					x.play(anim, delta)
			"fan":
				m.play("idle", delta)
				for x: BossModel in pr.extra:
					x.visible = m.visible
					x.play("idle", delta)
			_:
				m.play("idle", delta)
		if pm != null:
			pm.play("happy" if near != Vector3.INF else "idle", delta)
			pm.face(seen - pm.global_position if seen != Vector3.INF else to_cam, delta * 0.4)


## The keepers of the stands and shops, each looking round at whoever's nearest (PlaceModels.Keeper).
func _keepers(delta: float) -> void:
	if world == null or not world.is_inside_tree():
		return
	var cam := world.get_viewport().get_camera_3d()
	for k: Node in world.get_tree().get_nodes_in_group(&"keepers"):
		var keeper := k as PlaceModels.Keeper
		if keeper != null and world.is_ancestor_of(keeper) and (cam == null or cam.global_position.distance_to(keeper.global_position) < 60.0):
			keeper.look(_nearest_far(keeper.global_position, PlaceModels.Keeper.REACH), delta)


## The nearest player within `reach` of `at` (Vector3.INF: none).
func _nearest_far(at: Vector3, reach: float) -> Vector3:
	var best := Vector3.INF
	var best_d := reach
	for p in world.players:
		var d := Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length()
		if d < best_d:
			best_d = d
			best = p.global_position
	return best


## The nearest player within NOTICE of `at` (Vector3.INF: none).
func _nearest(at: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_d := NOTICE
	for p in world.players:
		var d := Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length()
		if d < best_d:
			best_d = d
			best = p.global_position
	return best
