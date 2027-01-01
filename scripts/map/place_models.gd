class_name PlaceModels

## The islands' houses as places of their own, each island's different: Lucky Slots is a casino (a giant slot machine, a
## neon tower, a gold-domed palace, a saloon), an item house an NPC's stand (a gardener's cart, an ice kiosk, a witch's
## tent, a mine, a boat, a bazaar, a pod, a knight's pavilion), a 1-UP house a heart cottage or a card pavilion.
## Built round its own foot, facing +z, about 1.6 across (MapBuilder grows it), from parts merged into a few meshes; its
## keeper (Keeper) stays a model of its own, looking round at whoever's nearest. Looks only - but solids(), which is what
## you walk into and stand on: plain boxes, gables and spires, the same on every machine.

const RED := Color(0.86, 0.16, 0.24)
const GOLD := Color(1.0, 0.78, 0.26)
const CREAM := Color(1.0, 0.94, 0.8)
const DARK := Color(0.2, 0.11, 0.22)
const WOOD := Color(0.62, 0.43, 0.25)
const WOOD_DARK := Color(0.4, 0.26, 0.15)

## Which look each kind has, by its island's theme (any other theme: picked by where it stands).
const CASINOS := {"meadow": 0, "haunt": 1, "manor": 1, "alien": 1, "desert": 2, "castle": 2, "west": 3, "pirate": 3}
const STANDS := {"meadow": 0, "snow": 1, "haunt": 2, "manor": 2, "west": 3, "cave": 3, "pirate": 4, "desert": 5, "alien": 6, "castle": 7}
const STAND_NPC := ["guide_green", "guide_blue", "guide_purple", "guide_mole", "guide_owl", "guide_elder", "guide_wisp", "guide_knight"]
const HOMES := {"meadow": 0, "snow": 0, "haunt": 1, "manor": 1, "pirate": 0, "alien": 1, "castle": 1, "desert": 1, "west": 0}

static var _bulb_mat: ShaderMaterial
static var _sign_mat: StandardMaterial3D


static func clear_cache() -> void:
	_bulb_mat = null
	_sign_mat = null


## Which of its looks a `kind` of house has.
static func look_of(kind: String, theme: String, c: Vector2i) -> int:
	var table: Dictionary = {"slots": CASINOS, "lives": HOMES}.get(kind, STANDS)
	var many: int = {"slots": 4, "lives": 2, "petbox": 1}.get(kind, 8)
	return int(table.get(theme, posmod(c.x * 7 + c.y * 13, many)))


## What kind of place node `n` is (a party game's hut: "games"), which look it has, and what it's called.
static func kind_of(n: Dictionary) -> String:
	return "games" if str(n.get("type", "")) == "minigame" else str(n.get("kind", "items"))


static func look_at(m: MapData, n: Dictionary) -> int:
	var kind := kind_of(n)
	return GameHuts.look_of(str(n.get("game", "coin_rush"))) if kind == "games" else look_of(kind, m.theme, m.node_cell(n))


static func name_of(n: Dictionary) -> String:
	var kind := kind_of(n)
	return GameHuts.title_of(str(n.get("game", "coin_rush"))) if kind == "games" else str(MapBuilder.HOUSE_NAMES.get(kind, "Item House"))


## What's solid about it, before it's grown and turned: ["box", low, high], ["gable", half (x, z), eaves, ridge] or
## ["spire", half, edge, top, its middle].
static func solids(kind: String, look: int) -> Array:
	match kind:
		"games":
			return (GameHuts.SOLIDS[look] as Array).map(func(b: Array) -> Array: return ["box", b[0], b[1]])
		"slots":
			match look:
				0:
					return [["box", Vector3(-0.72, -0.4, -0.5), Vector3(0.72, 1.72, 0.52)], ["box", Vector3(-0.5, 1.6, -0.36), Vector3(0.5, 2.14, 0.3)]]
				1:
					return [["box", Vector3(-0.8, -0.4, -0.6), Vector3(0.8, 0.92, 0.6)], ["box", Vector3(-0.6, 0.8, -0.46), Vector3(0.6, 1.46, 0.38)],
						["box", Vector3(-0.34, 1.4, -0.34), Vector3(0.34, 2.2, 0.2)]]
				2:
					return [["box", Vector3(-0.78, -0.4, -0.6), Vector3(0.78, 1.1, 0.6)], ["spire", 0.52, 1.1, 2.0, Vector2.ZERO]]
			return [["box", Vector3(-0.8, -0.4, -0.6), Vector3(0.8, 1.16, 0.4)], ["box", Vector3(-0.84, 1.0, -0.6), Vector3(0.84, 1.24, 0.62)],
				["box", Vector3(-0.8, 1.1, 0.24), Vector3(0.8, 1.72, 0.4)]]
		"petbox":
			return [["box", Vector3(-0.95, -0.4, -0.7), Vector3(0.95, 0.5, 0.7)], ["box", Vector3(-0.55, 0.4, -0.55), Vector3(0.55, 1.75, 0.5)]]
		"lives":
			if look == 0:
				return [["box", Vector3(-0.66, -0.4, -0.6), Vector3(0.66, 0.98, 0.6)], ["spire", 0.84, 0.92, 1.72, Vector2.ZERO]]
			return [["box", Vector3(-0.76, -0.4, -0.56), Vector3(0.76, 1.12, 0.56)], ["gable", Vector2(0.86, 0.68), 1.06, 1.72]]
	var roof := {1: ["spire", 0.86, 1.36, 1.92, Vector2.ZERO], 2: ["spire", 0.9, 1.3, 2.16, Vector2.ZERO], 5: ["spire", 0.92, 1.36, 1.9, Vector2.ZERO],
		6: ["spire", 0.8, 1.4, 1.98, Vector2.ZERO], 3: ["gable", Vector2(0.94, 0.72), 1.36, 1.8], 7: ["spire", 0.9, 1.36, 2.1, Vector2.ZERO]}
	return [["box", Vector3(-0.8, -0.4, -0.6), Vector3(0.8, 1.42, 0.6)], roof.get(look, ["gable", Vector2(0.94, 0.76), 1.4, 1.72])]


## How high its sign floats, before it's grown.
static func height(kind: String, look: int) -> float:
	return {"games": GameHuts.HEIGHTS, "slots": [2.75, 2.85, 2.55, 2.3], "lives": [2.55, 2.5], "petbox": [2.75]}.get(kind, [2.15, 2.3, 2.5, 2.2, 2.45, 2.3, 2.4, 2.5])[look]


## Its solid parts onto `body`, at `top`, grown by `ns` and turned `turns` quarter turns.
static func add_solids(body: StaticBody3D, top: Vector3, ns: float, turns: int, kind: String, look: int) -> void:
	for s: Array in solids(kind, look):
		match str(s[0]):
			"box":
				MapBuilder.stall_collider(body, top, ns, turns, s[1], s[2])
			"gable":
				MapBuilder.gable_collider(body, top, (s[1] as Vector2) * ns, float(s[2]) * ns, float(s[3]) * ns, turns)
			"spire":
				MapBuilder.spire_collider(body, top, float(s[1]) * ns, float(s[2]) * ns, float(s[3]) * ns)


## The house itself. Presentation only.
static func build(kind: String, theme: String, look: int, seed_: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Place_%s" % kind
	var b := Kit.new(root, seed_)
	match kind:
		"slots":
			[_giant_slot, _neon_tower, _gold_palace, _saloon][look].call(b)
		"games":
			GameHuts.build(b, look)
		"lives":
			[_heart_cottage, _card_pavilion][look].call(b, theme)
		"petbox":
			_pet_box(b)
		_:
			_stand(b, look)
	b.finish()
	return root


## A builder: solid parts, bulbs that chase, flat signs (LuckyArt's symbols), each gathered into one mesh at the end.
class Kit:
	var root: Node3D
	var rng := RandomNumberGenerator.new()
	var bulbs := SurfaceTool.new()
	var signs := SurfaceTool.new()
	var n_bulbs := 0
	var n_signs := 0
	var keepers: Array[Node] = []
	var pieces: Array = []  # (its parts, joined at the end: MapFaith.merge_parts)

	func _init(p_root: Node3D, seed_: int) -> void:
		root = p_root
		rng.seed = seed_
		bulbs.begin(Mesh.PRIMITIVE_TRIANGLES)
		signs.begin(Mesh.PRIMITIVE_TRIANGLES)

	func part(mesh: Mesh, at: Vector3, col: Color, rot := Vector3.ZERO, glow := false) -> void:
		# (under the islands' bright sun a pale colour burns out to plain white, its shape and its shading gone: brought down)
		var c := col
		if not glow:
			c.v = minf(c.v, 1.0) * lerpf(0.88, 0.72, c.v * (1.0 - c.s))
		pieces.append([mesh, Transform3D(Basis.from_euler(rot), at), c, glow])

	func slab(size: Vector3, at: Vector3, col: Color, rot := Vector3.ZERO, glow := false) -> void:
		part(MapBuilder._slab(size), at, col, rot, glow)

	func rod(r0: float, r1: float, h: float, at: Vector3, col: Color, rot := Vector3.ZERO, seg := 12, glow := false) -> void:
		part(MapBuilder._cyl(r0, r1, h, seg), at, col, rot, glow)

	func ball(r: float, at: Vector3, col: Color, tall := 1.0, glow := false) -> void:
		part(MapBuilder._shape([3, r, tall], func() -> SphereMesh:
			var m := SphereMesh.new()
			m.radius = r
			m.height = r * 2.0 * tall
			m.radial_segments = 14
			m.rings = 7
			return m), at, col, Vector3.ZERO, glow)

	## A ring lying flat (`rot` to stand it up).
	func ring(r: float, thick: float, at: Vector3, col: Color, rot := Vector3.ZERO, glow := false) -> void:
		part(MapBuilder._shape([4, r, thick], func() -> TorusMesh:
			var m := TorusMesh.new()
			m.inner_radius = r - thick
			m.outer_radius = r + thick
			m.rings = 20
			m.ring_segments = 6
			return m), at, col, rot, glow)

	## A light: `i` is its place in the chase.
	func bulb(at: Vector3, i: int, r := 0.032, col := Color(1.0, 0.85, 0.4)) -> void:
		var top := at + Vector3(0, r, 0)
		var low := at - Vector3(0, r, 0)
		for k in 6:
			var a := TAU * k / 6.0
			var c := TAU * (k + 1) / 6.0
			var p := at + Vector3(cos(a), 0, sin(a)) * r
			var q := at + Vector3(cos(c), 0, sin(c)) * r
			for v: Vector3 in [top, p, q, low, q, p]:
				bulbs.set_color(col)
				bulbs.set_uv(Vector2(i % 3, 0))
				bulbs.set_normal((v - at).normalized())
				bulbs.add_vertex(v)
		n_bulbs += 1

	func bulb_row(from: Vector3, to: Vector3, n: int, r := 0.032, col := Color(1.0, 0.85, 0.4)) -> void:
		for i in n:
			bulb(from.lerp(to, float(i) / maxi(n - 1, 1)), i, r, col)

	## A symbol standing up at `at`, facing +z (`turn`: round y).
	func sign_(symbol: String, at: Vector3, size: float, turn := 0.0) -> void:
		var uv := LuckyArt.uv(symbol)
		var bs := Basis(Vector3.UP, turn)
		var c := [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			var p: Vector2 = c[k]
			signs.set_normal(bs * Vector3(0, 0, 1))
			signs.set_uv(uv.position + Vector2(p.x + 0.5, 0.5 - p.y) * uv.size)
			signs.add_vertex(at + bs * Vector3(p.x, p.y, 0) * size)
		n_signs += 1

	## Letters on the front.
	func words(text: String, at: Vector3, tall: float, col := Color(1, 0.95, 0.75)) -> void:
		var l := Label3D.new()
		l.font = LuckyArt.font()
		l.text = text
		l.font_size = 64
		l.outline_size = 18
		l.pixel_size = tall / 64.0
		l.modulate = col
		l.outline_modulate = Color(0.12, 0.07, 0.13)
		l.position = at
		l.double_sided = false
		root.add_child(l)

	## A striped awning along x, sloping down to the front, its edge scalloped.
	func awning(w: float, back: float, front: float, y1: float, y0: float, a: Color, b: Color, n := 8) -> void:
		var run := Vector2(front - back, y0 - y1)
		for i in n:
			var x := -w * 0.5 + w * (i + 0.5) / n
			var col := a if i % 2 == 0 else b
			slab(Vector3(w / n, 0.05, run.length()), Vector3(x, (y0 + y1) * 0.5, (front + back) * 0.5), col, Vector3(atan2(-run.y, run.x), 0, 0))
			rod(w / n * 0.5, w / n * 0.5, 0.035, Vector3(x, y0 - 0.02, front), col, Vector3(PI * 0.5, 0, 0), 10)

	## Rows of shingles up a gable's two slopes.
	func shingles(half: Vector2, y0: float, y1: float, a: Color, b: Color) -> void:
		var rise := Vector2(half.y, y1 - y0)
		var tilt := atan2(rise.y, rise.x)
		var rows := 5
		var n := 8
		for side: float in [-1.0, 1.0]:
			for r in rows:
				var u := (r + 0.5) / rows
				for i in n:
					var x := -half.x + half.x * 2.0 * (i + 0.5) / n + (half.x / n * 0.5 if r % 2 == 0 else -half.x / n * 0.5) * 0.6
					var col := a.lerp(b, rng.randf())
					slab(Vector3(half.x * 2.0 / n * 0.94, 0.05, rise.length() / rows * 1.22),
						Vector3(x, lerpf(y0, y1, u) + 0.01, side * half.y * (1.0 - u)), col, Vector3((tilt + 0.1) * side, 0, 0))
		rod(0.05, 0.05, half.x * 2.1, Vector3(0, y1 + 0.03, 0), b.darkened(0.25), Vector3(0, 0, PI * 0.5), 8)

	## A cone of shingles, in rings.
	func cone(r: float, y0: float, y1: float, a: Color, b: Color, rings := 5, seg := 14) -> void:
		for i in rings:
			var u := float(i) / rings
			var u1 := float(i + 1) / rings
			rod(r * (1.0 - u1) + 0.02, r * (1.0 - u) + 0.03, (y1 - y0) / rings * 1.12, Vector3(0, lerpf(y0, y1, (u + u1) * 0.5), 0), a if i % 2 == 0 else b, Vector3.ZERO, seg)

	## A little treasure chest, its lid open by `open`.
	func chest(at: Vector3, s: float, col: Color, turn := 0.0, open := 0.0) -> void:
		var bs := Basis(Vector3.UP, turn)
		var put := func(size: Vector3, p: Vector3, c: Color, tilt := 0.0, glow := false) -> void:
			slab(size * s, at + bs * p * s, c, Vector3(tilt, turn, 0), glow)
		put.call(Vector3(1.0, 0.5, 0.66), Vector3(0, 0.25, 0), col)
		for x: float in [-0.36, 0.36]:
			put.call(Vector3(0.12, 0.54, 0.7), Vector3(x, 0.26, 0), GOLD)
		if open > 0.0:
			put.call(Vector3(0.9, 0.06, 0.56), Vector3(0, 0.5, 0), Color(1.0, 0.86, 0.4), 0.0, true)
		var hinge := Vector3(0, 0.52, -0.33)
		var lid := Basis(Vector3.RIGHT, -open * 1.3)
		put.call(Vector3(1.02, 0.2, 0.68), hinge + lid * Vector3(0, 0.1, 0.33), col.lightened(0.18), -open * 1.3)
		put.call(Vector3(0.9, 0.12, 0.5), hinge + lid * Vector3(0, 0.25, 0.33), col.lightened(0.28), -open * 1.3)
		put.call(Vector3(0.2, 0.22, 0.08), hinge + lid * Vector3(0, 0.0, 0.7), GOLD, -open * 1.3)

	## Someone behind the counter: they look round at whoever's nearest.
	func keeper(model: String, at: Vector3, tall: float, hat := "") -> void:
		var k := Keeper.new(model, tall, hat)
		k.position = at
		root.add_child(k)
		keepers.append(k)

	func finish() -> void:
		MapFaith.merge_parts(root, keepers, true, pieces)
		if n_bulbs > 0:
			var mi := MeshInstance3D.new()
			mi.name = "Bulbs"
			mi.mesh = bulbs.commit()
			mi.material_override = PlaceModels.bulb_material()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		if n_signs > 0:
			var mi := MeshInstance3D.new()
			mi.name = "Signs"
			mi.mesh = signs.commit()
			mi.material_override = PlaceModels.sign_material()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)


## A keeper: an NPC's model (its picture with models off), turning a little toward the nearest player. MapProps looks
## after it each frame.
class Keeper extends Node3D:
	const TURN := 0.95       # as far round as it looks, either way (radians): it's minding a counter
	const REACH := 16.0      # how near a player has to be for it to look
	var model: BossModel
	var turn := 0.0          # which way it's looking, round from square on

	func _init(key: String, tall: float, hat := "") -> void:
		name = "Keeper"
		var top := tall
		if Styles.models("pets") and BossModel.has_model(key):
			model = BossModel.new(key)
			model.face_now(Vector3(0, 0, 1))
			model.fade_with_distance()
			add_child(model)
			var box := MapProps._bounds(model)
			var k := box.size.y * model.scale.y
			if k > 0.001:
				model.scale *= tall / k
				top = box.end.y * model.scale.y
		else:
			var tex := Hud.sprite_icon("sprout_v%s" % key.trim_prefix("pet_") if key.begins_with("pet_") else key)
			if tex == null:
				tex = Hud.sprite_icon("sprout_v0")
			if tex != null:
				var sp := Sprite3D.new()
				sp.texture = tex
				sp.pixel_size = tall / maxf(tex.get_height(), 1.0)
				sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				sp.position.y = tall * 0.5
				add_child(sp)
		match hat:
			"top":
				MapBuilder._part(self, MapBuilder._cyl(tall * 0.36, tall * 0.36, 0.025, 14), Vector3(0, top * 0.95, 0), DARK)
				MapBuilder._part(self, MapBuilder._cyl(tall * 0.24, tall * 0.21, tall * 0.32, 14), Vector3(0, top * 0.95 + tall * 0.16, 0), DARK)
				MapBuilder._part(self, MapBuilder._cyl(tall * 0.225, tall * 0.22, tall * 0.08, 14), Vector3(0, top * 0.95 + tall * 0.05, 0), RED)
			"band":  # (the shop sprouts' red headband)
				var band := TorusMesh.new()
				band.inner_radius = 0.2
				band.outer_radius = 0.25
				MapBuilder._part(self, band, Vector3(0, 0.62, 0), Color(0.85, 0.2, 0.2), Vector3(deg_to_rad(-8.0), 0, 0))
				for kx: float in [0.06, 0.13]:
					MapBuilder._part(self, MapBuilder._slab(Vector3(0.08, 0.05, 0.05)), Vector3(0.2 + kx * 0.5, 0.6 - kx * 0.6, -0.12), Color(0.85, 0.2, 0.2), Vector3(0, 0.6, -0.6 - kx * 3.0))

	func _ready() -> void:
		add_to_group(&"keepers")

	## Looks toward `to` (Vector3.INF: nobody near, back to minding the shop).
	func look(to: Vector3, delta: float) -> void:
		var want := 0.0
		if to != Vector3.INF:
			var d := to - global_position
			var fwd := (get_parent() as Node3D).global_basis.z
			if Vector2(d.x, d.z).length() > 0.2:
				want = clampf(wrapf(atan2(d.x, d.z) - atan2(fwd.x, fwd.z), -PI, PI), -TURN, TURN)
		turn = lerpf(turn, want, 1.0 - exp(-4.0 * delta))
		rotation.y = turn
		if model != null:
			model.play("idle", delta)


static func bulb_material() -> ShaderMaterial:
	if _bulb_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	float on = step(2.0, mod(floor(TIME * 5.0) + UV.x, 3.0));
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(c * 0.45, mix(c, vec3(1.0), 0.45) * 1.25, on);
}
"""
		_bulb_mat = ShaderMaterial.new()
		_bulb_mat.shader = sh
	return _bulb_mat


static func sign_material() -> StandardMaterial3D:
	if _sign_mat == null:
		_sign_mat = StandardMaterial3D.new()
		_sign_mat.albedo_texture = LuckyArt.sheet()
		_sign_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_sign_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_sign_mat.alpha_scissor_threshold = 0.5
		_sign_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_sign_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _sign_mat


# ============================================================================
# Lucky Slots
# ============================================================================

## An arched double door with a carpet up to it.
static func _casino_door(b: Kit, z: float, carpet := RED) -> void:
	b.slab(Vector3(0.44, 0.5, 0.04), Vector3(0, 0.29, z), GOLD)
	b.rod(0.22, 0.22, 0.04, Vector3(0, 0.54, z), GOLD, Vector3(PI * 0.5, 0, 0), 18)
	for x: float in [-0.09, 0.09]:
		b.slab(Vector3(0.165, 0.46, 0.05), Vector3(x, 0.27, z + 0.01), Color(0.42, 0.12, 0.16))
		b.slab(Vector3(0.1, 0.16, 0.06), Vector3(x, 0.38, z + 0.012), Color(1.0, 0.82, 0.45), Vector3.ZERO, true)
		b.slab(Vector3(0.1, 0.1, 0.06), Vector3(x, 0.17, z + 0.012), Color(0.55, 0.2, 0.2))
		b.ball(0.02, Vector3(x * 0.25, 0.27, z + 0.05), GOLD)
	b.rod(0.15, 0.15, 0.05, Vector3(0, 0.53, z + 0.012), Color(1.0, 0.7, 0.35), Vector3(PI * 0.5, 0, 0), 16, true)
	b.slab(Vector3(0.36, 0.03, 0.32), Vector3(0, 0.02, z + 0.17), carpet)
	for x: float in [-0.19, 0.19]:
		b.slab(Vector3(0.03, 0.035, 0.32), Vector3(x, 0.02, z + 0.17), GOLD)


## A slot machine you could live in: a red cabinet, three great reels, a lever as tall as a player, a crown of lights.
static func _giant_slot(b: Kit) -> void:
	b.slab(Vector3(1.6, 0.1, 1.16), Vector3(0, 0.05, 0), GOLD.darkened(0.15))
	b.slab(Vector3(1.4, 1.6, 0.94), Vector3(0, 0.86, 0), RED)
	for x: float in [-0.7, 0.7]:   # (rounded gold corners, and ribs down its sides)
		for z: float in [-0.46, 0.46]:
			b.rod(0.07, 0.07, 1.62, Vector3(x, 0.86, z), GOLD)
		for k in 4:
			b.slab(Vector3(0.05, 1.3, 0.08), Vector3(x, 0.86, -0.3 + k * 0.2), RED.darkened(0.28))
	for y: float in [0.72, 1.66]:
		b.slab(Vector3(1.46, 0.07, 1.0), Vector3(0, y, 0), GOLD)
	_casino_door(b, 0.48)
	# the reels, in a gold frame
	b.slab(Vector3(1.24, 0.74, 0.05), Vector3(0, 1.2, 0.48), GOLD)
	b.slab(Vector3(1.14, 0.64, 0.05), Vector3(0, 1.2, 0.495), DARK)
	for i in 3:
		var x := (i - 1) * 0.37
		b.rod(0.4, 0.4, 0.33, Vector3(x, 1.2, 0.145), CREAM, Vector3(0, 0, PI * 0.5), 26)
		b.sign_(["seven", "seven", "seven"][i], Vector3(x, 1.2, 0.555), 0.3)
		b.sign_(["cherry", "bell", "star"][i], Vector3(x, 1.41, 0.532), 0.13)
		b.sign_(["diamond", "clover", "lemon"][i], Vector3(x, 0.99, 0.532), 0.13)
	b.bulb_row(Vector3(-0.59, 1.545, 0.52), Vector3(0.59, 1.545, 0.52), 11)
	b.bulb_row(Vector3(0.59, 0.855, 0.52), Vector3(-0.59, 0.855, 0.52), 11)
	# the crown: a stepped top with its name, a fan of lights, a star
	b.slab(Vector3(1.0, 0.44, 0.6), Vector3(0, 1.9, -0.03), Color(0.46, 0.1, 0.5))
	b.slab(Vector3(1.06, 0.06, 0.66), Vector3(0, 2.12, -0.03), GOLD)
	b.words("LUCKY SLOTS", Vector3(0, 1.92, 0.285), 0.16)
	b.bulb_row(Vector3(-0.47, 1.745, 0.29), Vector3(0.47, 1.745, 0.29), 9, 0.026)
	b.bulb_row(Vector3(0.47, 2.08, 0.29), Vector3(-0.47, 2.08, 0.29), 9, 0.026)
	for i in 7:
		var a := lerpf(-1.05, 1.05, i / 6.0)
		var d := Vector3(sin(a), cos(a), 0)
		b.rod(0.018, 0.026, 0.26, Vector3(0, 2.14, -0.03) + d * 0.24, [GOLD, CREAM][i % 2], Vector3(0, 0, -a), 6)
		b.bulb(Vector3(0, 2.14, -0.03) + d * 0.4, i, 0.045, Color.from_hsv(i / 7.0, 0.65, 1.0))
	b.sign_("star", Vector3(0, 2.3, 0.02), 0.34)
	# the lever
	b.rod(0.1, 0.1, 0.12, Vector3(0.79, 0.95, 0.1), Color(0.75, 0.75, 0.82), Vector3(0, 0, PI * 0.5), 14)
	b.rod(0.035, 0.035, 0.75, Vector3(0.87, 1.3, 0.1), Color(0.85, 0.85, 0.92), Vector3(0, 0, -0.06), 10)
	b.ball(0.12, Vector3(0.895, 1.7, 0.1), RED.lightened(0.1))
	# a spill of coins either side of the door
	for i in 16:
		var side := -1.0 if i % 2 == 0 else 1.0
		b.rod(0.06, 0.06, 0.022, Vector3(side * (0.34 + b.rng.randf() * 0.32), 0.11 + b.rng.randf() * 0.07, 0.5 + b.rng.randf() * 0.12), GOLD,
			Vector3(b.rng.randf() * 0.8, 0, b.rng.randf() * 0.8), 10)


## A tower of neon on a haunted (or a far-off) shore: three stepped floors, tubes of light, dice at its door.
static func _neon_tower(b: Kit) -> void:
	var wall := Color(0.2, 0.13, 0.4)
	var pink := Color(1.0, 0.32, 0.75)
	var cyan := Color(0.3, 0.92, 1.0)
	b.slab(Vector3(1.7, 0.08, 1.3), Vector3(0, 0.04, 0), DARK)
	var tiers := [[1.5, 1.08, 0.08, 0.9, 0.0], [1.12, 0.78, 0.9, 1.44, -0.04], [0.6, 0.48, 1.44, 2.16, -0.07]]
	for t in tiers.size():
		var r: Array = tiers[t]
		var h: float = r[3] - r[2]
		b.slab(Vector3(r[0], h, r[1]), Vector3(0, (r[2] + r[3]) * 0.5, r[4]), wall.lightened(t * 0.07))
		b.slab(Vector3(r[0] + 0.1, 0.07, r[1] + 0.1), Vector3(0, r[3] - 0.01, r[4]), Color(0.5, 0.36, 0.72))
		var col: Color = [pink, cyan, Color(1.0, 0.8, 0.3)][t]
		var hw: float = r[0] * 0.5 + 0.03
		var hd: float = r[1] * 0.5 + 0.03
		b.rod(0.022, 0.022, hw * 2.0, Vector3(0, r[3] - 0.08, r[4] + hd), col, Vector3(0, 0, PI * 0.5), 8, true)
		for s: float in [-1.0, 1.0]:
			b.rod(0.022, 0.022, hd * 2.0, Vector3(s * hw, r[3] - 0.08, r[4]), col, Vector3(PI * 0.5, 0, 0), 8, true)
			b.rod(0.026, 0.026, h - 0.1, Vector3(s * (hw - 0.03), (r[2] + r[3]) * 0.5, r[4] + hd), col, Vector3.ZERO, 8, true)
		# lit windows, each row its own
		var n: int = [0, 5, 2][t]
		for i in n:
			for side: float in [1.0, -1.0]:
				b.slab(Vector3(0.1, h * 0.42, 0.03), Vector3((i - (n - 1) * 0.5) * 0.2, (r[2] + r[3]) * 0.5 - 0.02, r[4] + side * (r[1] * 0.5 + 0.005)),
					Color(1.0, 0.85, 0.5) if (i + t) % 2 == 0 else Color(0.6, 0.85, 1.0), Vector3.ZERO, true)
	for side: float in [-1.0, 1.0]:  # (tall arched windows by the door, and columns striped with light)
		b.slab(Vector3(0.24, 0.36, 0.04), Vector3(side * 0.42, 0.42, 0.54), Color(1.0, 0.75, 0.5), Vector3.ZERO, true)
		b.rod(0.12, 0.12, 0.04, Vector3(side * 0.42, 0.6, 0.54), Color(1.0, 0.75, 0.5), Vector3(PI * 0.5, 0, 0), 14, true)
		b.slab(Vector3(0.02, 0.5, 0.06), Vector3(side * 0.42, 0.46, 0.545), wall)
		b.rod(0.05, 0.06, 0.8, Vector3(side * 0.27, 0.46, 0.6), Color(0.75, 0.62, 0.95), Vector3.ZERO, 12)
		for k in 4:
			b.ring(0.06, 0.012, Vector3(side * 0.27, 0.2 + k * 0.17, 0.6), cyan if k % 2 == 0 else pink, Vector3.ZERO, true)
		# a great die by the steps
		var at := Vector3(side * 0.68, 0.18, 0.64)
		b.slab(Vector3(0.2, 0.2, 0.2), at, CREAM, Vector3(0, side * 0.5, 0))
		var bs := Basis(Vector3.UP, side * 0.5)
		for p: Vector2 in [Vector2(-0.05, -0.05), Vector2(0.05, 0.05), Vector2.ZERO] if side < 0.0 else [Vector2(-0.05, -0.05), Vector2(0.05, 0.05), Vector2(-0.05, 0.05), Vector2(0.05, -0.05)]:
			b.ball(0.02, at + bs * Vector3(p.x, p.y, 0.1), RED)
			b.ball(0.02, at + bs * Vector3(p.x, 0.1, p.y), RED)
	_casino_door(b, 0.55, Color(0.5, 0.1, 0.5))
	# the marquee over the door, jutting out
	b.slab(Vector3(0.96, 0.26, 0.2), Vector3(0, 0.86, 0.6), Color(0.95, 0.2, 0.55))
	b.words("LUCKY SLOTS", Vector3(0, 0.865, 0.706), 0.15)
	b.bulb_row(Vector3(-0.46, 0.975, 0.71), Vector3(0.46, 0.975, 0.71), 12, 0.022)
	b.bulb_row(Vector3(0.46, 0.745, 0.71), Vector3(-0.46, 0.745, 0.71), 12, 0.022)
	# the sign down the tower, and the diamond turning up top
	for i in 3:
		b.sign_(["seven", "clover", "bell"][i], Vector3(0, 1.98 - i * 0.2, 0.2), 0.2)
	b.rod(0.03, 0.05, 0.16, Vector3(0, 2.24, -0.07), GOLD)
	b.ring(0.23, 0.02, Vector3(0, 2.5, -0.07), pink, Vector3(PI * 0.5, 0, 0), true)
	b.ring(0.29, 0.016, Vector3(0, 2.5, -0.07), cyan, Vector3(PI * 0.5, 0, 0), true)
	b.sign_("diamond", Vector3(0, 2.5, -0.06), 0.36)


## A palace in the sand: pale walls inlaid with colour, a gold onion dome, two slim towers.
static func _gold_palace(b: Kit) -> void:
	var wall := Color(0.98, 0.86, 0.66)
	var teal := Color(0.12, 0.62, 0.64)
	b.slab(Vector3(1.7, 0.1, 1.3), Vector3(0, 0.05, 0), Color(0.8, 0.6, 0.4))
	b.slab(Vector3(1.4, 0.98, 1.06), Vector3(0, 0.58, 0), wall)
	b.slab(Vector3(1.5, 0.08, 1.16), Vector3(0, 1.06, 0), GOLD)
	for y: float in [0.16, 0.92]:  # (bands of tiles)
		for i in 14:
			var x := -0.65 + i * 0.1
			for z: float in [0.535, -0.535]:
				b.slab(Vector3(0.07, 0.07, 0.02), Vector3(x, y, z), [teal, Color(0.9, 0.35, 0.3), Color(0.2, 0.35, 0.72)][i % 3], Vector3(0, 0, PI * 0.25))
		for i in 10:
			for x: float in [0.705, -0.705]:
				b.slab(Vector3(0.02, 0.07, 0.07), Vector3(x, y, -0.45 + i * 0.1), [teal, GOLD][i % 2], Vector3(PI * 0.25, 0, 0))
	for i in 9:  # (merlons along the top)
		b.slab(Vector3(0.09, 0.1, 0.06), Vector3(-0.64 + i * 0.16, 1.14, 0.53), wall.lightened(0.2))
	for side: float in [-1.0, 1.0]:
		# a pointed window
		b.slab(Vector3(0.22, 0.32, 0.04), Vector3(side * 0.45, 0.48, 0.53), GOLD)
		b.slab(Vector3(0.155, 0.155, 0.04), Vector3(side * 0.45, 0.64, 0.53), GOLD, Vector3(0, 0, PI * 0.25))
		b.slab(Vector3(0.15, 0.28, 0.05), Vector3(side * 0.45, 0.48, 0.535), Color(1.0, 0.7, 0.35), Vector3.ZERO, true)
		b.slab(Vector3(0.105, 0.105, 0.05), Vector3(side * 0.45, 0.62, 0.535), Color(1.0, 0.7, 0.35), Vector3(0, 0, PI * 0.25), true)
		# a tower, its balcony, its own little dome
		var tx := side * 0.74
		b.rod(0.085, 0.1, 1.5, Vector3(tx, 0.8, 0.5), wall.lightened(0.15), Vector3.ZERO, 12)
		for k in 5:
			b.rod(0.103, 0.106, 0.035, Vector3(tx, 0.3 + k * 0.24, 0.5), teal if k % 2 == 0 else GOLD, Vector3.ZERO, 12)
		b.rod(0.15, 0.1, 0.09, Vector3(tx, 1.54, 0.5), GOLD, Vector3.ZERO, 12)
		b.ball(0.13, Vector3(tx, 1.68, 0.5), teal, 1.1)
		b.rod(0.0, 0.07, 0.18, Vector3(tx, 1.86, 0.5), teal, Vector3.ZERO, 10)
		b.ball(0.035, Vector3(tx, 1.96, 0.5), GOLD)
		b.bulb(Vector3(tx, 1.6, 0.66), int(side + 1.0), 0.03)
	_casino_door(b, 0.55, teal)
	# the great dome: its drum with windows, ribs over it, a spike and a crown
	b.rod(0.5, 0.52, 0.18, Vector3(0, 1.18, -0.02), wall.lightened(0.15), Vector3.ZERO, 20)
	for i in 12:
		var a := TAU * i / 12.0
		b.slab(Vector3(0.09, 0.1, 0.03), Vector3(sin(a) * 0.51, 1.18, -0.02 + cos(a) * 0.51), Color(1.0, 0.75, 0.4), Vector3(0, a, 0), true)
	b.ring(0.53, 0.03, Vector3(0, 1.28, -0.02), GOLD.darkened(0.1))
	b.ball(0.54, Vector3(0, 1.52, -0.02), GOLD, 0.92)
	b.rod(0.03, 0.26, 0.24, Vector3(0, 2.06, -0.02), GOLD, Vector3.ZERO, 16)
	for i in 8:
		b.ring(0.545, 0.014, Vector3(0, 1.52, -0.02), Color(0.88, 0.5, 0.16), Vector3(PI * 0.5, PI * i / 8.0, 0))
	b.rod(0.015, 0.02, 0.22, Vector3(0, 2.26, -0.02), GOLD)
	b.sign_("star", Vector3(0, 2.36, 0.0), 0.26)
	# its name on a banner over the door
	b.slab(Vector3(1.0, 0.22, 0.06), Vector3(0, 0.86, 0.6), Color(0.5, 0.12, 0.42))
	b.slab(Vector3(1.06, 0.03, 0.08), Vector3(0, 0.98, 0.6), GOLD)
	b.slab(Vector3(1.06, 0.03, 0.08), Vector3(0, 0.74, 0.6), GOLD)
	b.words("LUCKY SLOTS", Vector3(0, 0.865, 0.635), 0.15)
	b.sign_("diamond", Vector3(-0.66, 0.2, 0.68), 0.26)
	b.sign_("coins", Vector3(0.66, 0.2, 0.68), 0.26)


## A frontier saloon: a tall false front, a porch and its railings, swing doors, lanterns, a wagon wheel.
static func _saloon(b: Kit) -> void:
	var board := Color(0.75, 0.33, 0.26)
	b.slab(Vector3(1.7, 0.1, 1.34), Vector3(0, 0.05, 0.02), WOOD_DARK)
	for i in 8:
		b.slab(Vector3(1.66, 0.02, 0.012), Vector3(0, 0.105, -0.5 + i * 0.16), WOOD)
	for i in 10:  # (clapboard: each board overlaps the one under it)
		b.slab(Vector3(1.5, 0.12, 0.92 + 0.02 * (i % 2)), Vector3(0, 0.16 + i * 0.1, -0.1), board.darkened(0.12 * (i % 2)))
	b.slab(Vector3(1.6, 0.06, 1.0), Vector3(0, 1.15, -0.1), WOOD_DARK)
	# the false front, stepped, its cornice
	b.slab(Vector3(1.58, 0.44, 0.1), Vector3(0, 1.38, 0.32), Color(0.2, 0.42, 0.42))
	b.slab(Vector3(1.0, 0.2, 0.1), Vector3(0, 1.66, 0.32), Color(0.2, 0.42, 0.42))
	b.slab(Vector3(1.66, 0.06, 0.18), Vector3(0, 1.6, 0.32), GOLD.darkened(0.1))
	b.slab(Vector3(1.1, 0.06, 0.18), Vector3(0, 1.77, 0.32), GOLD.darkened(0.1))
	for i in 9:
		b.slab(Vector3(0.05, 0.08, 0.12), Vector3(-0.72 + i * 0.18, 1.55, 0.36), CREAM)
	b.slab(Vector3(1.3, 0.28, 0.03), Vector3(0, 1.38, 0.385), CREAM)
	b.words("LUCKY SLOTS", Vector3(0, 1.385, 0.405), 0.19, Color(1.0, 0.85, 0.4))
	b.bulb_row(Vector3(-0.62, 1.55, 0.41), Vector3(0.62, 1.55, 0.41), 15, 0.022)
	b.bulb_row(Vector3(0.62, 1.215, 0.41), Vector3(-0.62, 1.215, 0.41), 15, 0.022)
	b.sign_("horseshoe", Vector3(0, 1.93, 0.36), 0.32)
	b.sign_("clover", Vector3(-0.68, 1.76, 0.36), 0.24)
	b.sign_("clover", Vector3(0.68, 1.76, 0.36), 0.24)
	# the porch: its roof, turned posts, railings
	b.awning(1.68, 0.28, 0.64, 1.18, 1.04, Color(0.86, 0.7, 0.42), Color(0.62, 0.3, 0.2), 12)
	for x: float in [-0.78, -0.3, 0.3, 0.78]:
		b.rod(0.03, 0.035, 0.94, Vector3(x, 0.56, 0.58), CREAM, Vector3.ZERO, 8)
		b.ball(0.05, Vector3(x, 0.42, 0.58), CREAM)
		b.ball(0.05, Vector3(x, 0.86, 0.58), CREAM)
	for side: float in [-1.0, 1.0]:
		b.slab(Vector3(0.46, 0.04, 0.05), Vector3(side * 0.54, 0.38, 0.58), CREAM)
		for i in 5:
			b.slab(Vector3(0.025, 0.26, 0.025), Vector3(side * (0.36 + i * 0.09), 0.24, 0.58), CREAM)
		# a window, its curtains
		b.slab(Vector3(0.32, 0.38, 0.04), Vector3(side * 0.47, 0.64, 0.37), WOOD_DARK)
		b.slab(Vector3(0.26, 0.32, 0.05), Vector3(side * 0.47, 0.64, 0.375), Color(1.0, 0.8, 0.45), Vector3.ZERO, true)
		for k: float in [-1.0, 1.0]:
			b.slab(Vector3(0.07, 0.3, 0.055), Vector3(side * 0.47 + k * 0.095, 0.65, 0.38), RED)
		b.slab(Vector3(0.02, 0.32, 0.06), Vector3(side * 0.47, 0.64, 0.38), WOOD_DARK)
		# a swing door
		b.slab(Vector3(0.16, 0.3, 0.03), Vector3(side * 0.1, 0.42, 0.43), WOOD, Vector3(0, side * 0.35, 0))
		for k in 4:
			b.slab(Vector3(0.12, 0.02, 0.045), Vector3(side * 0.1, 0.32 + k * 0.065, 0.435), WOOD_DARK, Vector3(0, side * 0.35, 0))
		# a lantern on its post
		b.slab(Vector3(0.07, 0.1, 0.07), Vector3(side * 0.3, 0.92, 0.66), Color(1.0, 0.8, 0.4), Vector3.ZERO, true)
		b.slab(Vector3(0.1, 0.025, 0.1), Vector3(side * 0.3, 0.98, 0.66), DARK)
	b.slab(Vector3(0.4, 0.78, 0.04), Vector3(0, 0.5, 0.36), Color(0.22, 0.1, 0.1))
	b.slab(Vector3(0.46, 0.05, 0.08), Vector3(0, 0.9, 0.38), GOLD)
	# a barrel, a wagon wheel, a chimney of stones
	b.rod(0.11, 0.11, 0.28, Vector3(-0.68, 0.24, 0.5), WOOD, Vector3.ZERO, 12)
	for y: float in [0.15, 0.33]:
		b.rod(0.117, 0.117, 0.025, Vector3(-0.68, y, 0.5), DARK, Vector3.ZERO, 12)
	b.ring(0.17, 0.02, Vector3(0.83, 0.28, 0.2), WOOD_DARK, Vector3(0, 0, PI * 0.5 - 0.12))
	for i in 4:
		b.slab(Vector3(0.02, 0.32, 0.025), Vector3(0.83, 0.28, 0.2), WOOD, Vector3(PI * i / 4.0, 0, -0.12))
	for i in 5:
		b.slab(Vector3(0.2, 0.1, 0.2), Vector3(-0.5, 1.22 + i * 0.1, -0.35), Color(0.6, 0.56, 0.55).darkened(0.15 * (i % 2)), Vector3(0, i * 0.2, 0))


# ============================================================================
# The item stands: an NPC, their counter, their mystery chests
# ============================================================================

static func _stand(b: Kit, look: int) -> void:
	# [counter, its trim, chests' colour, floor]
	var c: Array = [
		[Color(0.52, 0.72, 0.34), CREAM, Color(0.62, 0.36, 0.78), WOOD],
		[Color(0.7, 0.9, 1.0), Color.WHITE, Color(0.3, 0.5, 0.85), Color(0.86, 0.94, 1.0)],
		[Color(0.34, 0.2, 0.46), Color(0.6, 0.95, 0.5), Color(0.3, 0.55, 0.4), Color(0.26, 0.2, 0.32)],
		[Color(0.58, 0.42, 0.28), Color(0.75, 0.72, 0.7), Color(0.72, 0.42, 0.24), Color(0.5, 0.42, 0.36)],
		[Color(0.5, 0.3, 0.18), GOLD, Color(0.7, 0.22, 0.2), Color(0.66, 0.5, 0.32)],
		[Color(0.82, 0.38, 0.22), GOLD, Color(0.16, 0.5, 0.56), Color(0.78, 0.24, 0.3)],
		[Color(0.42, 0.34, 0.78), Color(0.4, 1.0, 0.85), Color(0.86, 0.36, 0.72), Color(0.55, 0.56, 0.7)],
		[Color(0.56, 0.56, 0.62), RED, Color(0.36, 0.38, 0.5), Color(0.5, 0.48, 0.52)]][look]
	b.slab(Vector3(1.66, 0.09, 1.26), Vector3(0, 0.045, 0), c[3])
	for i in 6:
		b.slab(Vector3(1.62, 0.02, 0.014), Vector3(0, 0.095, -0.5 + i * 0.2), (c[3] as Color).darkened(0.25))
	# the counter, panelled, its top overhanging, three mystery chests along it
	b.slab(Vector3(1.5, 0.5, 0.3), Vector3(0, 0.34, 0.38), c[0])
	b.slab(Vector3(1.6, 0.06, 0.4), Vector3(0, 0.62, 0.39), (c[1] as Color) if look != 1 else Color(0.5, 0.75, 0.95))
	for i in 5:
		var x := (i - 2) * 0.3
		b.slab(Vector3(0.24, 0.36, 0.03), Vector3(x, 0.34, 0.535), (c[0] as Color).lightened(0.2 if i % 2 == 0 else 0.08))
		b.sign_(["question", "star", "chest", "star", "question"][i], Vector3(x, 0.35, 0.56), 0.22)
	b.chest(Vector3(-0.54, 0.65, 0.4), 0.3, c[2], 0.15)
	b.chest(Vector3(0.54, 0.65, 0.4), 0.3, c[2], -0.15, 0.8)
	# more of them stacked behind
	b.chest(Vector3(-0.56, 0.09, -0.3), 0.4, (c[2] as Color).darkened(0.12), 0.3)
	b.chest(Vector3(-0.54, 0.4, -0.3), 0.3, c[2], -0.2)
	b.chest(Vector3(0.57, 0.09, -0.3), 0.4, (c[2] as Color).darkened(0.12), -0.35)
	b.chest(Vector3(0.55, 0.4, -0.3), 0.3, (c[2] as Color).lightened(0.12), 0.25)
	b.slab(Vector3(0.44, 0.24, 0.36), Vector3(0, 0.2, -0.02), WOOD_DARK)  # (what the keeper stands on)
	b.keeper(STAND_NPC[look], Vector3(0, 0.32, 0.0), 0.78)
	[_garden, _ice, _witch, _mine, _boat, _bazaar, _pod, _pavilion][look].call(b)


static func _posts(b: Kit, col: Color, y: float, r := 0.04) -> void:
	for x: float in [-0.76, 0.76]:
		for z: float in [-0.54, 0.54]:
			b.rod(r, r * 1.15, y - 0.08, Vector3(x, 0.08 + (y - 0.08) * 0.5, z), col, Vector3.ZERO, 8)


## A name board hung under the roof's front edge.
static func _board(b: Kit, y: float, z: float, col: Color, trim: Color, symbols := true) -> void:
	b.slab(Vector3(1.02, 0.2, 0.05), Vector3(0, y, z), trim)
	b.slab(Vector3(0.96, 0.15, 0.06), Vector3(0, y, z + 0.004), col)
	b.words("MYSTERY", Vector3(0, y + 0.003, z + 0.038), 0.13)
	if symbols:
		for s: float in [-1.0, 1.0]:
			b.sign_("chest", Vector3(s * 0.42, y + 0.02, z + 0.05), 0.2)


## A gardener's cart: a striped awning, wheels, pots and window boxes full of flowers.
static func _garden(b: Kit) -> void:
	_posts(b, CREAM, 1.44)
	b.awning(1.84, 0.0, 0.74, 1.72, 1.42, Color(0.95, 0.45, 0.5), CREAM, 10)
	b.awning(1.84, 0.0, -0.74, 1.72, 1.42, Color(0.95, 0.45, 0.5), CREAM, 10)
	b.rod(0.05, 0.05, 1.9, Vector3(0, 1.74, 0), Color(0.52, 0.72, 0.34), Vector3(0, 0, PI * 0.5), 8)
	_board(b, 1.37, 0.84, Color(0.3, 0.55, 0.26), CREAM)
	for s: float in [-1.0, 1.0]:
		b.ring(0.25, 0.03, Vector3(s * 0.86, 0.27, 0.06), WOOD_DARK, Vector3(0, 0, PI * 0.5))
		b.ball(0.05, Vector3(s * 0.88, 0.27, 0.06), GOLD)
		for i in 4:
			b.slab(Vector3(0.025, 0.46, 0.03), Vector3(s * 0.86, 0.27, 0.06), WOOD, Vector3(PI * i / 4.0, 0, 0))
	var cols := [Color(1.0, 0.45, 0.6), Color(1.0, 0.85, 0.3), Color(0.7, 0.5, 1.0), Color(1, 1, 1), Color(1.0, 0.6, 0.25)]
	for i in 15:  # (flowers along the roof's ridge)
		var x := -0.86 + i * 0.123
		b.ball(0.045, Vector3(x, 1.8, 0), Color(0.36, 0.66, 0.3))
		b.ball(0.036, Vector3(x + 0.03, 1.85 + 0.02 * sin(i * 2.0), 0.035), cols[i % 5], 0.7)
	for i in 4:  # (pots by the counter)
		var at := Vector3([-0.68, -0.44, 0.46, 0.7][i], 0.09, 0.62)
		b.rod(0.075, 0.055, 0.12, at + Vector3(0, 0.06, 0), Color(0.82, 0.42, 0.26), Vector3.ZERO, 10)
		b.ball(0.075, at + Vector3(0, 0.16, 0), Color(0.34, 0.66, 0.3), 0.8)
		for k in 4:
			var a := k * 1.7 + i
			b.ball(0.034, at + Vector3(cos(a) * 0.05, 0.2 + 0.02 * k, sin(a) * 0.05), cols[(i + k) % 5])


## An ice kiosk: blocks of ice, a snow-capped dome, icicles, a strip of pennants.
static func _ice(b: Kit) -> void:
	var ice := Color(0.62, 0.86, 1.0)
	for x: float in [-0.74, 0.74]:
		for z: float in [-0.5, 0.52]:
			for k in 5:
				b.slab(Vector3(0.16, 0.25, 0.16), Vector3(x, 0.21 + k * 0.26, z), ice.lightened(0.25 * ((k + int(z > 0)) % 2)), Vector3(0, 0.12 * (k % 3 - 1), 0))
	b.slab(Vector3(1.36, 1.2, 0.08), Vector3(0, 0.7, -0.54), Color(0.44, 0.7, 0.94))
	for i in 12:
		b.slab(Vector3(0.3, 0.02, 0.1), Vector3(-0.5 + (i % 4) * 0.34, 0.35 + (i / 4) * 0.3, -0.53), Color.WHITE)
	b.rod(0.88, 0.9, 0.12, Vector3(0, 1.4, 0), ice.lightened(0.3), Vector3.ZERO, 20)
	b.ball(0.84, Vector3(0, 1.42, 0), Color(0.97, 0.99, 1.0), 0.62)
	for i in 16:  # (blocks round the dome, and icicles off its rim)
		var a := TAU * i / 16.0
		b.slab(Vector3(0.3, 0.13, 0.07), Vector3(sin(a) * 0.8, 1.52, cos(a) * 0.8), ice if i % 2 == 0 else ice.lightened(0.35), Vector3(-0.35, a, 0))
		b.rod(0.03, 0.0, 0.12 + 0.1 * (i * 7 % 3) * 0.5, Vector3(sin(a) * 0.88, 1.28, cos(a) * 0.88), ice.lightened(0.2), Vector3.ZERO, 6)
	b.ball(0.1, Vector3(0, 1.98, 0), RED)
	_board(b, 1.36, 0.95, Color(0.2, 0.42, 0.75), Color.WHITE)
	for s: float in [-1.0, 1.0]:  # (a snowman's cousin each side: a lamp in a snowball)
		b.ball(0.12, Vector3(s * 0.72, 0.19, 0.64), Color.WHITE)
		b.ball(0.07, Vector3(s * 0.72, 0.34, 0.64), Color(1.0, 0.85, 0.5), 1.0, true)


## A witch's tent: a tall crooked hat of a roof, patches, bubbling pots, candles.
static func _witch(b: Kit) -> void:
	var cloth := Color(0.36, 0.2, 0.5)
	_posts(b, Color(0.3, 0.2, 0.2), 1.36)
	b.slab(Vector3(1.5, 1.24, 0.05), Vector3(0, 0.7, -0.55), cloth.darkened(0.3))
	b.cone(0.98, 1.28, 2.06, cloth, Color(0.5, 0.28, 0.62), 6, 12)
	b.rod(0.0, 0.14, 0.36, Vector3(0.09, 2.12, 0), cloth, Vector3(0, 0, -0.5), 10)
	b.ball(0.06, Vector3(0.2, 2.26, 0), Color(0.6, 1.0, 0.5), 1.0, true)
	b.ring(0.62, 0.035, Vector3(0, 1.6, 0), Color(0.95, 0.65, 0.2))
	b.slab(Vector3(0.2, 0.16, 0.05), Vector3(0, 1.6, 0.63), GOLD, Vector3(-0.5, 0, 0))
	for i in 12:  # (stars and moons sewn round it)
		var a := TAU * i / 12.0 + 0.2
		b.ball(0.035, Vector3(sin(a) * 0.86, 1.42, cos(a) * 0.86), [GOLD, Color(0.6, 1.0, 0.5), Color(0.9, 0.7, 1.0)][i % 3], 1.0, true)
	_board(b, 1.36, 1.03, Color(0.2, 0.1, 0.3), Color(0.6, 0.95, 0.5))
	for s: float in [-1.0, 1.0]:
		b.ball(0.14, Vector3(s * 0.7, 0.22, 0.6), Color(0.16, 0.14, 0.2), 0.9)
		b.ring(0.12, 0.022, Vector3(s * 0.7, 0.32, 0.6), Color(0.3, 0.28, 0.36))
		for k in 4:
			b.ball(0.03 + 0.012 * (k % 2), Vector3(s * 0.7 + cos(k * 1.8) * 0.06, 0.34 + 0.05 * k * 0.6, 0.6 + sin(k * 1.8) * 0.05), Color(0.5, 1.0, 0.45), 1.0, true)
		for k in 3:
			b.rod(0.022, 0.026, 0.09 + 0.04 * k, Vector3(s * (0.22 + k * 0.06), 0.69 + 0.02 * k, 0.46), CREAM, Vector3.ZERO, 8)
			b.ball(0.02, Vector3(s * (0.22 + k * 0.06), 0.76 + 0.04 * k, 0.46), Color(1.0, 0.75, 0.3), 1.5, true)


## A mine's mouth: timber props, a plank roof, a cart of gems, a lamp.
static func _mine(b: Kit) -> void:
	for x: float in [-0.76, 0.76]:
		for z: float in [-0.5, 0.52]:
			b.slab(Vector3(0.13, 1.32, 0.13), Vector3(x, 0.74, z), WOOD, Vector3(0, 0.1, 0))
			b.slab(Vector3(0.15, 0.05, 0.15), Vector3(x, 0.3, z), Color(0.45, 0.42, 0.44))
	for z: float in [-0.5, 0.52]:
		b.slab(Vector3(1.76, 0.13, 0.14), Vector3(0, 1.36, z), WOOD_DARK)
		for s: float in [-1.0, 1.0]:
			b.slab(Vector3(0.09, 0.4, 0.09), Vector3(s * 0.6, 1.2, z), WOOD, Vector3(0, 0, s * -0.8))
	b.shingles(Vector2(0.94, 0.74), 1.4, 1.8, Color(0.6, 0.42, 0.26), Color(0.46, 0.3, 0.2))
	b.slab(Vector3(1.4, 1.2, 0.08), Vector3(0, 0.7, -0.52), Color(0.34, 0.28, 0.3))
	for i in 14:  # (rock at the back, gems in it)
		b.ball(0.13 + 0.05 * (i % 3), Vector3(-0.66 + (i % 7) * 0.22, 0.35 + (i / 7) * 0.5, -0.52), Color(0.46, 0.42, 0.46).darkened(0.1 * (i % 3)), 0.9)
	var gems := [Color(0.3, 0.9, 1.0), Color(1.0, 0.4, 0.7), Color(0.6, 1.0, 0.4), GOLD]
	for i in 8:
		b.rod(0.0, 0.045, 0.14, Vector3(-0.6 + i * 0.17, 0.62 + 0.3 * (i % 2), -0.38), gems[i % 4], Vector3(0.9, 0, 0.3 * (i % 3 - 1)), 5, true)
	_board(b, 1.2, 0.62, Color(0.42, 0.26, 0.16), Color(0.75, 0.72, 0.7))
	b.slab(Vector3(0.26, 0.16, 0.2), Vector3(0.72, 0.24, 0.62), Color(0.5, 0.5, 0.56))
	for i in 7:
		b.rod(0.0, 0.05, 0.1, Vector3(0.63 + (i % 4) * 0.06, 0.35 + 0.03 * (i / 4), 0.58 + (i / 4) * 0.08), gems[i % 4], Vector3(0.3 * (i % 3), i, 0), 5)
	for x: float in [0.64, 0.8]:
		b.rod(0.05, 0.05, 0.03, Vector3(x, 0.13, 0.73), DARK, Vector3(PI * 0.5, 0, 0), 10)
	b.slab(Vector3(0.03, 0.36, 0.03), Vector3(-0.72, 0.27, 0.64), WOOD, Vector3(0, 0, 0.4))  # (a pick, leant there)
	b.slab(Vector3(0.28, 0.05, 0.04), Vector3(-0.79, 0.43, 0.64), Color(0.65, 0.66, 0.72), Vector3(0, 0, 0.4))
	b.ball(0.06, Vector3(-0.5, 1.2, 0.64), Color(1.0, 0.85, 0.45), 1.2, true)
	b.ball(0.06, Vector3(0.62, 1.2, 0.64), Color(1.0, 0.85, 0.45), 1.2, true)


## A beached boat: a striped sail for a roof, a mast and flag, a ship's wheel, barrels and rope.
static func _boat(b: Kit) -> void:
	for side: float in [-1.0, 1.0]:  # (its hull's planks up either side)
		for k in 4:
			b.slab(Vector3(0.05, 0.14, 1.24), Vector3(side * (0.78 + k * 0.025), 0.16 + k * 0.135, 0), [WOOD, WOOD_DARK][k % 2].lightened(0.06), Vector3(0, 0, side * -0.15))
		b.slab(Vector3(0.09, 0.05, 1.3), Vector3(side * 0.88, 0.7, 0), GOLD)
	_posts(b, WOOD_DARK, 1.44)
	b.awning(1.84, 0.0, 0.76, 1.72, 1.42, Color(0.9, 0.9, 0.86), Color(0.8, 0.2, 0.22), 7)
	b.awning(1.84, 0.0, -0.76, 1.72, 1.42, Color(0.9, 0.9, 0.86), Color(0.8, 0.2, 0.22), 7)
	b.rod(0.035, 0.045, 0.9, Vector3(0, 1.85, 0), WOOD_DARK, Vector3.ZERO, 8)
	b.slab(Vector3(0.44, 0.26, 0.02), Vector3(0.24, 2.14, 0), Color(0.16, 0.16, 0.24))
	b.sign_("star", Vector3(0.24, 2.14, 0.02), 0.2)
	b.sign_("star", Vector3(0.24, 2.14, -0.02), 0.2, PI)
	b.ball(0.05, Vector3(0, 2.32, 0), GOLD)
	_board(b, 1.37, 0.86, Color(0.16, 0.3, 0.44), GOLD)
	b.slab(Vector3(1.4, 1.1, 0.05), Vector3(0, 0.66, -0.54), WOOD_DARK.darkened(0.15))
	b.ring(0.24, 0.03, Vector3(0, 1.1, -0.48), WOOD, Vector3(PI * 0.5, 0, 0))
	for i in 4:
		b.slab(Vector3(0.03, 0.62, 0.03), Vector3(0, 1.1, -0.48), GOLD.darkened(0.2), Vector3(0, 0, PI * i / 4.0))
	for s: float in [-1.0, 1.0]:
		b.rod(0.11, 0.11, 0.26, Vector3(s * 0.72, 0.22, 0.66), WOOD, Vector3.ZERO, 12)
		for y: float in [0.14, 0.3]:
			b.rod(0.118, 0.118, 0.025, Vector3(s * 0.72, y, 0.66), DARK, Vector3.ZERO, 12)
	for k in 3:
		b.ring(0.1 - k * 0.012, 0.018, Vector3(-0.72, 0.37 + k * 0.03, 0.66), Color(0.86, 0.74, 0.5))
	for i in 6:
		b.rod(0.045, 0.045, 0.018, Vector3(0.68 + (i % 3) * 0.04, 0.36 + i * 0.016, 0.64 + (i % 2) * 0.05), GOLD, Vector3(0.2 * (i % 3), 0, 0.2), 10)


## A desert bazaar: a tasselled canopy in rich cloth, rugs, jars, hanging lamps.
static func _bazaar(b: Kit) -> void:
	var red := Color(0.8, 0.2, 0.3)
	var teal := Color(0.12, 0.6, 0.62)
	_posts(b, GOLD.darkened(0.15), 1.4)
	b.rod(0.03, 1.02, 0.5, Vector3(0, 1.62, 0), red, Vector3(0, PI * 0.25, 0), 4)
	for i in 4:  # (a gold seam down each corner, a band round)
		var a := PI * 0.5 * i + PI * 0.25
		b.slab(Vector3(0.05, 0.05, 1.12), Vector3(sin(a) * 0.5, 1.64, cos(a) * 0.5), GOLD, Vector3(0.46, a, 0))
	b.ball(0.09, Vector3(0, 1.9, 0), GOLD)
	for i in 12:
		for s: float in [-1.0, 1.0]:
			var x := -0.77 + i * 0.14
			b.rod(0.075, 0.075, 0.03, Vector3(x, 1.35, s * 0.74), [teal, GOLD, red][i % 3], Vector3(PI * 0.5, 0, 0), 10)
			b.rod(0.075, 0.075, 0.03, Vector3(s * 0.74, 1.35, x), [teal, GOLD, red][i % 3], Vector3(0, 0, PI * 0.5), 10)
			b.ball(0.02, Vector3(x, 1.26, s * 0.74), GOLD)
	for i in 5:  # (hung cloth at the back)
		b.slab(Vector3(0.29, 1.2, 0.05), Vector3(-0.58 + i * 0.29, 0.7, -0.54 + 0.03 * (i % 2)), [red, teal, Color(0.9, 0.6, 0.2), Color(0.45, 0.2, 0.5), teal][i])
		b.slab(Vector3(0.2, 0.2, 0.06), Vector3(-0.58 + i * 0.29, 0.86, -0.52 + 0.03 * (i % 2)), GOLD, Vector3(0, 0, PI * 0.25))
	_board(b, 1.36, 0.81, Color(0.45, 0.12, 0.34), GOLD)
	for s: float in [-1.0, 1.0]:
		b.rod(0.008, 0.008, 0.2, Vector3(s * 0.62, 1.2, 0.6), DARK, Vector3.ZERO, 5)
		b.ball(0.07, Vector3(s * 0.62, 1.05, 0.6), [Color(1.0, 0.6, 0.3), Color(0.4, 0.9, 0.85)][int(s > 0.0)], 1.3, true)
		b.ball(0.1, Vector3(s * 0.72, 0.2, 0.64), [teal, Color(0.86, 0.5, 0.26)][int(s > 0.0)], 1.2)
		b.rod(0.06, 0.045, 0.08, Vector3(s * 0.72, 0.34, 0.64), GOLD, Vector3.ZERO, 10)
		for k in 6:
			b.ball(0.016, Vector3(s * 0.72 + sin(k * 1.05) * 0.1, 0.21, 0.64 + cos(k * 1.05) * 0.1), GOLD)


## A trader's pod from another world: a glass dome's ribs, fins, rings of light, a dish.
static func _pod(b: Kit) -> void:
	var hull := Color(0.62, 0.6, 0.82)
	var glow := Color(0.4, 1.0, 0.85)
	for x: float in [-0.74, 0.74]:
		for z: float in [-0.5, 0.52]:
			b.rod(0.05, 0.08, 1.3, Vector3(x, 0.74, z), hull, Vector3.ZERO, 10)
			for k in 3:
				b.ring(0.07, 0.014, Vector3(x, 0.4 + k * 0.32, z), glow if k % 2 == 0 else Color(1.0, 0.5, 0.9), Vector3.ZERO, true)
	b.rod(0.84, 0.92, 0.12, Vector3(0, 1.42, 0), hull, Vector3.ZERO, 22)
	b.ring(0.9, 0.03, Vector3(0, 1.42, 0), glow, Vector3.ZERO, true)
	b.ball(0.74, Vector3(0, 1.46, 0), Color(0.5, 0.42, 0.86), 0.66)
	for i in 5:
		b.ball(0.07, Vector3(sin(i * 1.257) * 0.56, 1.76, cos(i * 1.257) * 0.56), [glow, Color(1.0, 0.5, 0.9)][i % 2], 0.7, true)
	for i in 14:
		var a := TAU * i / 14.0
		b.bulb(Vector3(sin(a) * 0.9, 1.35, cos(a) * 0.9), i, 0.035, Color(0.6, 1.0, 0.9))
	b.rod(0.015, 0.02, 0.24, Vector3(0, 2.05, 0), hull, Vector3.ZERO, 6)
	b.ball(0.06, Vector3(0, 2.2, 0), Color(1.0, 0.5, 0.9), 1.0, true)
	b.ring(0.13, 0.012, Vector3(0, 2.2, 0), glow, Vector3(0.4, 0, 0.3), true)
	b.slab(Vector3(1.34, 1.2, 0.06), Vector3(0, 0.7, -0.54), Color(0.2, 0.16, 0.36))
	for i in 18:  # (a wall of little screens)
		b.slab(Vector3(0.16, 0.12, 0.03), Vector3(-0.52 + (i % 6) * 0.21, 0.6 + (i / 6) * 0.2, -0.5), Color.from_hsv(0.45 + 0.09 * (i * 5 % 6), 0.6, 0.95), Vector3.ZERO, true)
	_board(b, 1.2, 0.64, Color(0.16, 0.1, 0.34), glow)
	for s: float in [-1.0, 1.0]:
		b.rod(0.0, 0.1, 0.34, Vector3(s * 0.74, 0.26, 0.64), [glow, Color(1.0, 0.5, 0.9)][int(s > 0.0)], Vector3(0, 0, s * -0.15), 6, true)
		b.rod(0.0, 0.07, 0.22, Vector3(s * 0.64, 0.2, 0.68), [Color(0.7, 0.6, 1.0), glow][int(s > 0.0)], Vector3(0, 0, s * 0.35), 6, true)


## A knight's pavilion: a round tournament tent, shields, pennants, a rack of lances.
static func _pavilion(b: Kit) -> void:
	_posts(b, Color(0.62, 0.62, 0.7), 1.36, 0.045)
	for i in 16:  # (the tent's roof, in stripes)
		var a := TAU * i / 16.0
		var col := RED if i % 2 == 0 else CREAM
		var st := PrismMesh.new()
		st.size = Vector3(0.38, 1.14, 0.04)
		b.part(st, Vector3(sin(a) * 0.47, 1.7, cos(a) * 0.47), col, Vector3(-0.92, a, 0))
		b.rod(0.09, 0.09, 0.03, Vector3(sin(a) * 0.9, 1.33, cos(a) * 0.9), col, Vector3(PI * 0.5, a, 0), 10)
	b.rod(0.1, 0.9, 0.62, Vector3(0, 1.66, 0), RED.darkened(0.2), Vector3.ZERO, 16)
	b.rod(0.02, 0.025, 0.4, Vector3(0, 2.18, 0), GOLD, Vector3.ZERO, 8)
	b.slab(Vector3(0.3, 0.15, 0.015), Vector3(0.16, 2.28, 0), Color(0.24, 0.36, 0.75))
	b.ball(0.045, Vector3(0, 2.4, 0), GOLD)
	b.slab(Vector3(1.44, 1.22, 0.05), Vector3(0, 0.7, -0.54), CREAM.darkened(0.08))
	for i in 5:
		b.slab(Vector3(0.14, 1.2, 0.06), Vector3(-0.58 + i * 0.29, 0.7, -0.535), RED)
	for i in 4:
		b.rod(0.018, 0.022, 1.1, Vector3(-0.3 + i * 0.2, 0.75, -0.46), WOOD, Vector3(0.06, 0, 0), 6)
		b.rod(0.0, 0.04, 0.14, Vector3(-0.3 + i * 0.2, 1.33, -0.5), Color(0.8, 0.82, 0.9), Vector3.ZERO, 6)
	_board(b, 1.36, 0.96, Color(0.24, 0.3, 0.6), GOLD)
	for s: float in [-1.0, 1.0]:  # (a shield on each front post)
		var at := Vector3(s * 0.76, 0.62, 0.62)
		b.rod(0.15, 0.15, 0.035, at, GOLD, Vector3(PI * 0.5, 0, 0), 18)
		b.rod(0.125, 0.125, 0.045, at, Color(0.24, 0.36, 0.75) if s < 0.0 else RED, Vector3(PI * 0.5, 0, 0), 18)
		b.slab(Vector3(0.04, 0.22, 0.055), at, CREAM)
		b.slab(Vector3(0.16, 0.04, 0.055), at + Vector3(0, 0.03, 0), CREAM)
		b.ball(0.07, Vector3(s * 0.76, 0.18, 0.66), Color(1.0, 0.7, 0.3), 1.3, true)


# ============================================================================
# The 1-UP house
# ============================================================================

## The crystal heart turning over it.
static func _heart_over(b: Kit, at: Vector3, s: float) -> void:
	var h := Rainbow.heart()
	h.position = at
	h.scale *= s
	b.root.add_child(h)


static func _heart_door(b: Kit, z: float, col: Color) -> void:
	b.slab(Vector3(0.38, 0.44, 0.05), Vector3(0, 0.31, z), CREAM)
	b.rod(0.19, 0.19, 0.05, Vector3(0, 0.53, z), CREAM, Vector3(PI * 0.5, 0, 0), 18)
	b.slab(Vector3(0.29, 0.42, 0.06), Vector3(0, 0.3, z + 0.005), col)
	b.rod(0.145, 0.145, 0.06, Vector3(0, 0.51, z + 0.005), col, Vector3(PI * 0.5, 0, 0), 18)
	b.slab(Vector3(0.012, 0.52, 0.065), Vector3(0, 0.36, z + 0.006), col.darkened(0.35))
	b.sign_("heart", Vector3(0, 0.5, z + 0.05), 0.19)
	b.ball(0.022, Vector3(0.05, 0.28, z + 0.045), GOLD)
	b.slab(Vector3(0.4, 0.05, 0.2), Vector3(0, 0.03, z + 0.12), Color(0.8, 0.74, 0.76))


## A round cottage under a tall shingled roof: heart windows, flower boxes, a rosy chimney.
static func _heart_cottage(b: Kit, theme: String) -> void:
	var roofs: Array = {"snow": [Color(0.36, 0.56, 0.9), Color(0.9, 0.95, 1.0)], "pirate": [Color(0.14, 0.6, 0.6), Color(0.95, 0.85, 0.6)]}.get(theme, [Color(0.92, 0.3, 0.42), Color(1.0, 0.62, 0.66)])
	var wall := Color(1.0, 0.93, 0.86)
	b.rod(0.76, 0.8, 0.1, Vector3(0, 0.05, 0), Color(0.72, 0.66, 0.7), Vector3.ZERO, 20)
	b.rod(0.6, 0.64, 0.9, Vector3(0, 0.52, 0), wall, Vector3.ZERO, 22)
	for i in 18:  # (stones round its foot)
		var a := TAU * i / 18.0
		b.ball(0.085 + 0.02 * (i % 3), Vector3(sin(a) * 0.65, 0.14, cos(a) * 0.65), Color(0.74, 0.68, 0.74).darkened(0.08 * (i % 3)), 0.8)
	for i in 6:  # (its timbers)
		var a := TAU * (i + 0.5) / 6.0
		b.slab(Vector3(0.06, 0.86, 0.05), Vector3(sin(a) * 0.63, 0.52, cos(a) * 0.63), WOOD, Vector3(0, a, 0))
	b.cone(0.92, 0.94, 1.66, roofs[0], roofs[1], 6, 20)
	for i in 20:  # (scallops along the eaves)
		var a := TAU * i / 20.0
		b.rod(0.12, 0.12, 0.04, Vector3(sin(a) * 0.93, 0.93, cos(a) * 0.93), roofs[i % 2], Vector3(PI * 0.5 - 0.35, a, 0), 10)
	_heart_door(b, 0.64, Color(0.86, 0.28, 0.4))
	for s: float in [-1.0, 1.0]:
		var a := s * 0.95
		var at := Vector3(sin(a) * 0.64, 0.6, cos(a) * 0.64)
		b.rod(0.15, 0.15, 0.05, at, CREAM, Vector3(PI * 0.5, a, 0), 18)
		b.rod(0.12, 0.12, 0.06, at + Vector3(sin(a), 0, cos(a)) * 0.006, Color(1.0, 0.8, 0.5), Vector3(PI * 0.5, a, 0), 18, true)
		b.sign_("heart", at + Vector3(sin(a), 0, cos(a)) * 0.055, 0.17, a)
		b.slab(Vector3(0.3, 0.07, 0.1), at + Vector3(sin(a) * 0.05, -0.2, cos(a) * 0.05), WOOD, Vector3(0, a, 0))
		for k in 4:
			var o := (k - 1.5) * 0.07
			b.ball(0.04, at + Vector3(sin(a) * 0.06 + cos(a) * o, -0.14, cos(a) * 0.06 - sin(a) * o), [Color(1, 0.5, 0.65), Color(1, 1, 1), Color(1.0, 0.8, 0.3), Color(0.4, 0.7, 0.35)][k])
	# a dormer with a heart of light, lamps by the door
	b.slab(Vector3(0.36, 0.32, 0.3), Vector3(0, 1.2, 0.56), wall)
	for s: float in [-1.0, 1.0]:
		b.slab(Vector3(0.32, 0.05, 0.42), Vector3(s * 0.11, 1.42, 0.56), roofs[0], Vector3(0, 0, s * -0.7))
		b.slab(Vector3(0.03, 0.42, 0.03), Vector3(s * 0.42, 0.24, 0.78), DARK)
		b.ball(0.06, Vector3(s * 0.42, 0.49, 0.78), Color(1.0, 0.6, 0.65), 1.1, true)
	b.sign_("heart", Vector3(0, 1.21, 0.72), 0.27)
	for i in 4:
		b.slab(Vector3(0.15, 0.1, 0.15), Vector3(-0.42, 1.22 + i * 0.1, -0.3), Color(0.8, 0.45, 0.45).darkened(0.12 * (i % 2)))
	b.slab(Vector3(0.2, 0.05, 0.2), Vector3(-0.42, 1.6, -0.3), Color(0.6, 0.55, 0.6))
	_heart_over(b, Vector3(0, 2.02, 0), 0.62)


## The Pet Sanctuary's Pet Box: a great glass globe with a light in it, held in a golden cradle on a stone step, a paw on its
## front, two little ears on top, and the bell that calls everyone to the plaza.
static func _pet_box(b: Kit) -> void:
	var stone := Color(0.78, 0.74, 0.7)
	var coral := Color(0.98, 0.46, 0.42)
	b.slab(Vector3(1.9, 0.14, 1.4), Vector3(0, 0.07, 0), stone.darkened(0.12))
	b.slab(Vector3(1.6, 0.16, 1.16), Vector3(0, 0.22, 0), stone)
	for i in 7:  # (flowers along the step)
		var x := -0.84 + i * 0.28
		b.ball(0.06, Vector3(x, 0.19, 0.63), [Color(1.0, 0.7, 0.85), Color(1.0, 0.9, 0.5), Color(0.75, 0.85, 1.0)][i % 3])
		b.ball(0.028, Vector3(x, 0.22, 0.68), GOLD)
	b.rod(0.5, 0.4, 0.28, Vector3(0, 0.44, 0), coral, Vector3.ZERO, 24)
	b.ring(0.43, 0.05, Vector3(0, 0.58, 0), GOLD)
	b.ball(0.56, Vector3(0, 1.1, 0), Color(0.62, 0.9, 1.0))  # the globe, half coral lid, half glass
	b.ball(0.575, Vector3(0, 1.13, -0.02), coral, 0.97)
	b.ring(0.57, 0.055, Vector3(0, 1.12, 0), GOLD)
	for s: float in [-1.0, 1.0]:  # ears
		b.rod(0.17, 0.03, 0.3, Vector3(0.33 * s, 1.66, 0), coral, Vector3(0, 0, -0.42 * s), 16)
		b.rod(0.1, 0.02, 0.2, Vector3(0.325 * s, 1.65, 0.07), Color(1.0, 0.82, 0.8), Vector3(0.12, 0, -0.42 * s), 16)
	# the window with the paw on it
	b.rod(0.34, 0.34, 0.08, Vector3(0, 1.1, 0.53), GOLD, Vector3(PI * 0.5, 0, 0), 28)
	b.rod(0.29, 0.29, 0.1, Vector3(0, 1.1, 0.54), Color(0.8, 0.96, 1.0), Vector3(PI * 0.5, 0, 0), 28, true)
	b.ball(0.11, Vector3(0, 1.04, 0.59), coral, 0.8)
	for k: Vector2 in [Vector2(-0.16, 1.13), Vector2(-0.06, 1.24), Vector2(0.06, 1.24), Vector2(0.16, 1.13)]:
		b.ball(0.05, Vector3(k.x, k.y, 0.59), coral)
	# the bell, on a post of its own
	b.rod(0.045, 0.045, 1.15, Vector3(0.82, 0.86, 0.1), WOOD)
	b.slab(Vector3(0.34, 0.06, 0.07), Vector3(0.7, 1.42, 0.1), WOOD_DARK)
	b.rod(0.13, 0.05, 0.19, Vector3(0.6, 1.26, 0.1), GOLD, Vector3.ZERO, 18)
	b.ball(0.04, Vector3(0.6, 1.15, 0.1), DARK)
	# and a bowl of treats
	b.rod(0.12, 0.17, 0.1, Vector3(-0.72, 0.35, 0.3), Color(0.4, 0.66, 1.0), Vector3.ZERO, 20)
	for i in 5:
		b.ball(0.05, Vector3(-0.72 + cos(i * 1.26) * 0.07, 0.42, 0.3 + sin(i * 1.26) * 0.07), Color(0.86, 0.56, 0.3))
	b.bulb_row(Vector3(-0.78, 0.31, 0.585), Vector3(0.78, 0.31, 0.585), 13, 0.026, Color(1.0, 0.8, 0.5))


## A pavilion of playing cards: giant hearts for walls, a card-fan gable, columns of candy stripe.
static func _card_pavilion(b: Kit, theme: String) -> void:
	var felt: Color = {"haunt": Color(0.34, 0.2, 0.5), "manor": Color(0.34, 0.2, 0.5), "alien": Color(0.14, 0.46, 0.6), "castle": Color(0.48, 0.12, 0.2)}.get(theme, Color(0.1, 0.5, 0.36))
	b.slab(Vector3(1.7, 0.1, 1.24), Vector3(0, 0.05, 0), GOLD.darkened(0.2))
	b.slab(Vector3(1.4, 1.0, 0.96), Vector3(0, 0.6, 0), felt)
	b.slab(Vector3(1.6, 0.08, 1.16), Vector3(0, 1.1, 0), GOLD)
	b.shingles(Vector2(0.86, 0.68), 1.12, 1.72, felt.lightened(0.3), felt.lightened(0.12))
	for z: float in [0.5, -0.5]:  # (cards stood along the walls)
		for x: float in [-0.5, 0.5]:
			b.slab(Vector3(0.36, 0.6, 0.03), Vector3(x, 0.56, z), CREAM, Vector3(0, 0, -0.05 * signf(x)))
			b.slab(Vector3(0.31, 0.55, 0.035), Vector3(x, 0.56, z), Color(1.0, 0.99, 0.95), Vector3(0, 0, -0.05 * signf(x)))
	for i in 2:
		var x := -0.5 + i * 1.0
		b.sign_(["heart2", "heart3"][i], Vector3(x, 0.58, 0.535), 0.3)
		for o: Vector2 in [Vector2(-0.1, 0.21), Vector2(0.1, -0.21)]:
			b.sign_("heart", Vector3(x + o.x, 0.56 + o.y, 0.535), 0.09)
	for s: float in [-1.0, 1.0]:
		for k in 2:
			b.slab(Vector3(0.03, 0.6, 0.36), Vector3(s * 0.71, 0.56, -0.22 + k * 0.44), CREAM)
			b.sign_("heart", Vector3(s * 0.735, 0.56, -0.22 + k * 0.44), 0.26, s * PI * 0.5)
		for z: float in [-0.52, 0.54]:
			for k in 7:
				b.rod(0.065, 0.065, 0.145, Vector3(s * 0.76, 0.17 + k * 0.142, z), RED if k % 2 == 0 else CREAM, Vector3.ZERO, 12)
			b.ball(0.085, Vector3(s * 0.76, 1.2, z), GOLD)
	_heart_door(b, 0.5, Color(0.8, 0.18, 0.32))
	# a fan of cards over the door, lights along the eaves
	for i in 5:
		var a := (i - 2) * 0.32
		b.slab(Vector3(0.22, 0.34, 0.02), Vector3(sin(a) * 0.24, 1.2 + cos(a) * 0.24, 0.6 + 0.012 * i), CREAM, Vector3(0, 0, -a))
	b.sign_("heart", Vector3(0, 1.4, 0.69), 0.34)
	b.bulb_row(Vector3(-0.72, 1.05, 0.6), Vector3(0.72, 1.05, 0.6), 15, 0.026, Color(1.0, 0.6, 0.7))
	b.bulb_row(Vector3(0.72, 1.05, -0.6), Vector3(-0.72, 1.05, -0.6), 15, 0.026, Color(1.0, 0.6, 0.7))
	_heart_over(b, Vector3(0, 1.98, 0), 0.62)
