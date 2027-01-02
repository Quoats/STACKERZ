class_name MapBuilder

## Builds the 3D diorama for a MapData: textured terrain (with collision),
## water, stone pedestals carrying a miniature of each level, gold path
## rails, houses, pipes and props. Everything static is merged into a few
## meshes so the map renders in a handful of draw calls.

## In a browser the sun's shadow has two splits, not four (each split draws every shadow caster again).
static var LITE_SHADOWS := OS.has_feature("web")
## Vertex colours are written as sRGB (as drawn, picked by eye). The browser's renderer (Compatibility) shows them as
## they are; Forward+ (PC) takes them for linear light unless told, and every colour came out pale - red mushroom
## caps pink, leaves near white. So on PC they're marked sRGB (and shaders reading COLOR convert: vcol()).
static var VCOL_SRGB := RenderingServer.get_current_rendering_method() != "gl_compatibility"
## The props that never move merged into one mesh (merge_static) - hundreds of little meshes, each drawn again
## for the shadows, become one draw - with see_through()'s material: trees and rocks thin out round the players
## the camera follows, and they're coloured the same on PC as in the browser. (Was the browser's only.)
static var MERGE_STATICS := true
## The island's land and path rails drawn in regions too (split_regions), not one whole-island mesh each.
static var SPLIT_LAND := true

const CELL := MapData.CELL
const STEP := MapData.STEP
const TOP := {"g": "grass_top", "p": "path_top", "s": "sand_top", "r": "rock_top", "n": "snow_top",
	"i": "ice_top", "h": "haunt_top", "c": "cave_top", "k": "castle_top", "b": "planks",
	"a": "autumn_top", "f": "flowers_top", "m": "swamp_top", "t": "plaza_top", "l": "lava_top", "y": "crystal_top",
	"d": "canyon_top", "z": "alien_top", "w": "sand_top", "q": "crumble_top", "o": "bounce_top", "e": "conveyor_top",
	"u": "conveyor_top", "j": "conveyor_top", "v": "conveyor_top", "x": "molten_top"}
const SIDE := {"g": "grass_side", "p": "dirt_side", "s": "sand_side", "r": "rock_side", "n": "snow_side",
	"i": "snow_side", "h": "haunt_side", "c": "cave_side", "k": "castle_side", "b": "planks",
	"a": "autumn_side", "f": "grass_side", "m": "swamp_side", "t": "stone_side", "l": "lava_side", "y": "crystal_side",
	"d": "canyon_side", "z": "alien_side", "w": "rock_side", "q": "crumble_side", "o": "rock_side", "e": "rock_side",
	"u": "rock_side", "j": "rock_side", "v": "rock_side", "x": "molten_side"}
## A conveyor's arrows (drawn pointing east) turned its way: how far round its tile's corners go.
const CONVEYOR_TURN := {"e": 0, "j": 1, "u": 2, "v": 3}
const SIDE_PLAIN := {"g": "dirt_side", "n": "snow_side", "h": "haunt_side", "a": "dirt_side", "f": "dirt_side"}
## Relief (MapData.relief): a hillside steeper than this (its top's normal this far from up) is a rock face, not grass.
const CLIFF_NY := 0.62
const CLIFF := {"s": "sand_side", "w": "sand_side", "d": "canyon_side", "h": "haunt_side", "c": "cave_side", "k": "castle_side",
	"m": "swamp_side", "l": "lava_side", "y": "crystal_side", "z": "alien_side", "x": "molten_side"}
## Houses by kind (a node's "kind"): Toad houses (MapMenus) and the shop.
const HOUSE_NAMES := {"items": "Item House", "slots": "Lucky Slots", "lives": "1-UP House", "shop": "Shop",
	"minigame": "Minigame", "petbox": "Pet Box"}

static var _atlas_mat: StandardMaterial3D
static var _atlas_ink := false  # which art style _atlas_mat was built for
static var _vcolor_mat: StandardMaterial3D


## Drop the cached materials (on shutdown, so nothing outlives the engine).
static func clear_cache() -> void:
	_atlas_mat = null
	_atlas_ao = null
	_atlas_ao_of = null
	_vcolor_mat = null
	_shapes.clear()
	_pieced.clear()
	_pieced_mat = null
	_terrain_shader = null
	TreeModels.clear_cache()
	MapTrails.clear_cache()
	LockedLook.clear_cache()
	PlaceModels.clear_cache()
	EntranceModels.clear_cache()
	VerseWax.clear_cache()
	WorldTrees.clear_cache()
	InkLines.clear_cache()
	_grass_shader = null
	_tuft_mesh = null
	_flower_mesh = null


# ============================================================================
# Materials / UVs
# ============================================================================

static func atlas_material() -> StandardMaterial3D:
	if _atlas_mat == null or _atlas_ink != Art.ink_on():
		_atlas_ink = Art.ink_on()
		_atlas_mat = StandardMaterial3D.new()
		_atlas_mat.albedo_texture = load(Art.map_path())
		_atlas_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if _atlas_ink \
			else BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_atlas_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_atlas_mat.roughness = 1.0
		_atlas_mat.metallic_specular = 0.0
	return _atlas_mat


## The terrain's atlas material, wearing its baked shade (_bake_ao's vertex colours). Follows atlas_material()'s art style.
static var _atlas_ao: StandardMaterial3D
static var _atlas_ao_of: StandardMaterial3D


static func atlas_ao_material() -> StandardMaterial3D:
	var base := atlas_material()
	if _atlas_ao == null or _atlas_ao_of != base:
		_atlas_ao = base.duplicate() as StandardMaterial3D
		_atlas_ao.vertex_color_use_as_albedo = true
		_atlas_ao.vertex_color_is_srgb = MapBuilder.VCOL_SRGB  # (the colours are sRGB, as drawn: see VCOL_SRGB)
		_atlas_ao_of = base
	return _atlas_ao


static func vcolor_material() -> StandardMaterial3D:
	if _vcolor_mat == null:
		_vcolor_mat = StandardMaterial3D.new()
		_vcolor_mat.vertex_color_use_as_albedo = true
		_vcolor_mat.vertex_color_is_srgb = MapBuilder.VCOL_SRGB  # (the colours are sRGB, as drawn: see VCOL_SRGB)
		_vcolor_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_vcolor_mat.roughness = 1.0
		_vcolor_mat.metallic_specular = 0.0
	return _vcolor_mat


static func uv_rect(tile: String) -> Rect2:
	var m: Dictionary = Art.atlas().map
	var c: Array = m.index.get(tile, [0, 0])
	var cols := float(m.cols)
	var rows := float(m.rows)
	var inset := 0.002
	return Rect2(c[0] / cols + inset, c[1] / rows + inset, 1.0 / cols - inset * 2, 1.0 / rows - inset * 2)


## Quad a-b-c-d (any winding; materials draw both sides) with tile UVs.
## v_repeat stretches the tile vertically (for tall cliff faces).
static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, tile: String, v_frac := 1.0, turn := 0) -> void:
	var r := uv_rect(tile)
	var uvs: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + r.size.y * v_frac),
		Vector2(r.position.x, r.position.y + r.size.y * v_frac)]
	var uv_a := uvs[turn % 4]  # (turned: a conveyor's arrows its way)
	var uv_b := uvs[(turn + 1) % 4]
	var uv_c := uvs[(turn + 2) % 4]
	var uv_d := uvs[(turn + 3) % 4]
	for v in [[a, uv_a], [b, uv_b], [c, uv_c], [a, uv_a], [c, uv_c], [d, uv_d]]:
		st.set_normal(n)
		st.set_uv(v[1])
		st.add_vertex(v[0])


## Textured box from min to max.
static func box(st: SurfaceTool, mn: Vector3, mx: Vector3, top: String, side: String, bottom := false) -> void:
	quad(st, Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3.UP, top)
	var hfrac := clampf((mx.y - mn.y) / CELL, 0.1, 1.0)
	quad(st, Vector3(mn.x, mx.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z), Vector3.BACK, side, hfrac)
	quad(st, Vector3(mx.x, mx.y, mn.z), Vector3(mn.x, mx.y, mn.z), Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3.FORWARD, side, hfrac)
	quad(st, Vector3(mn.x, mx.y, mn.z), Vector3(mn.x, mx.y, mx.z), Vector3(mn.x, mn.y, mx.z), Vector3(mn.x, mn.y, mn.z), Vector3.LEFT, side, hfrac)
	quad(st, Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3.RIGHT, side, hfrac)
	if bottom:
		quad(st, Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z), Vector3.DOWN, side)


static func cbox(st: SurfaceTool, mn: Vector3, mx: Vector3, col: Color) -> void:
	## Vertex-colored box (miniatures, flags). Top a bit lighter, sides darker.
	var faces := [
		[[Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z)], Vector3.UP, 1.1],
		[[Vector3(mn.x, mx.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z)], Vector3.BACK, 1.0],
		[[Vector3(mx.x, mx.y, mn.z), Vector3(mn.x, mx.y, mn.z), Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z)], Vector3.FORWARD, 0.8],
		[[Vector3(mn.x, mx.y, mn.z), Vector3(mn.x, mx.y, mx.z), Vector3(mn.x, mn.y, mx.z), Vector3(mn.x, mn.y, mn.z)], Vector3.LEFT, 0.85],
		[[Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z)], Vector3.RIGHT, 0.85],
	]
	for f in faces:
		var c: Color = col * f[2]
		c.a = 1.0
		var p: Array = f[0]
		for v in [p[0], p[1], p[2], p[0], p[2], p[3]]:
			st.set_color(c)
			st.set_normal(f[1])
			st.add_vertex(v)


# ============================================================================
# The whole diorama
# ============================================================================

## Builds everything static on a map under `parent`: terrain, water, gold rails,
## nodes (level pedestals with a miniature of the level, houses, pipes, labels),
## props, and catalog-entity sprites. The map scene passes its progress in
## `state`; the World Editor's
## preview passes nothing and sees every node open.
##   unlocked: func(node) -> bool       cleared: func(node) -> bool
##   medal: func(level_path, n) -> bool  taken: func(prop_key) -> bool (coins, ? blocks)
##   collide: bool (default true) - collision for players to walk on
## Returns what the map scene animates: {"blocks": [{node, key, used, base_y,
## bump, mat, tex}], "coins": [{node, key}], "interactives": [{node, type,
## position}], "enemies": [{node, type, top, entity, key}] (MapEnemies brings them to
## life), "medals": {node id: [Sprite3D]}, "chests": [{node, lid, key,
## tier, opened, at}]}.
const CHEST_PX := 0.045  # world units per pixel of the 22 px chest art (about a metre across)
const CHEST_STRETCH := 1.12  # (a chest is boxy: the players' billboard STRETCH made it a tall cabinet)


## A treasure chest on the map (Chest): its body and its lid as two
## camera-facing sprites, the lid off already if `opened`. Its tier is rolled
## from `key` for "auto", the same on every machine.
static func chest(parent: Node3D, top: Vector3, tier: String, key: String, opened: bool, theme: String) -> Dictionary:
	var t := Chest.tier_of(tier, hash(key))
	var tex := Vfx.chest_texture(Chest.skin_of(t, theme))
	var lid_rows := int(Vfx.data().get("chest_lid", 9))
	var k := float(Vfx.chest_k())
	var holder := Node3D.new()
	holder.name = "MapEntity_chest"
	holder.position = top
	parent.add_child(holder)
	var parts: Array[Sprite3D] = []
	for part in [[lid_rows, 22 - lid_rows], [0, lid_rows]]:
		var sp := Sprite3D.new()
		if tex != null:
			var at := AtlasTexture.new()
			at.atlas = tex.atlas
			at.region = Rect2(tex.region.position + Vector2(0, part[0] * k), Vector2(22, part[1]) * k)
			sp.texture = at
		sp.pixel_size = CHEST_PX / k
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR if k > 1.0 else BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.scale.y = CHEST_STRETCH  # (seen from above: a touch taller, like the players' billboards)
		sp.position.y = (22 - part[0] - part[1] * 0.5) * CHEST_PX * CHEST_STRETCH  # (rows up from its bottom)
		holder.add_child(sp)
		parts.append(sp)
	parts[1].visible = not opened
	if not opened:
		Vfx.ambient(holder, "chest")
	return {"node": holder, "lid": parts[1], "body": parts[0], "key": key, "tier": t, "opened": opened, "at": top, "lid_t": -1.0,
		"model": null}


## A coin as a 3D coin (the Items style 3D): a thick gold disc with a raised face, shining - sky-lit gold, a
## bright rim, a sun highlight and a glint sweeping across it - turned for real as it spins (WorldMap). Its
## sprite (the 2D coin) hides meanwhile; off, the sprite again.
static var _coin_mesh: Mesh
static var _coin_face: Mesh
static var _coin_mat: ShaderMaterial
static var _coin_face_mat: ShaderMaterial
const COIN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 base = vec3(1.0, 0.76, 0.18);
uniform float glint_speed = 0.55;
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-v, n), 0.0)).xyz;   // what the gold mirrors, in the world
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	// polished gold: a bright sky above a sharp horizon, a dark ground below (as chrome reads)
	float env = r.y > 0.0 ? mix(1.05, 1.55, smoothstep(0.0, 0.8, r.y)) : mix(0.7, 0.5, smoothstep(0.0, -0.6, r.y));
	env += smoothstep(0.06, 0.0, abs(r.y)) * 0.6;                                // the horizon's bright line
	vec3 c = base * env;
	c += vec3(1.0, 0.93, 0.62) * pow(1.0 - ndv, 2.2) * 0.9;                      // the rim
	c += vec3(1.0, 0.98, 0.9) * pow(clamp(dot(normalize(r), normalize(vec3(0.35, 0.85, 0.4))), 0.0, 1.0), 40.0) * 2.2;  // the sun
	float band = fract(TIME * glint_speed + (wp.x + wp.y + wp.z) * 0.7);
	c += vec3(1.0, 1.0, 0.92) * smoothstep(0.86, 1.0, band) * smoothstep(1.0, 0.97, band) * 3.0;  // a glint sweeping over
	ALBEDO = c;
}
"""


static var _coin_looks: Dictionary = {}   # a coin look (CoinKinds) -> [its rim material, its face material]


## The rim and face materials of a coin look (CoinKinds.FACE: gold, silver, bronze, red, blue, green).
static func _coin_look_mats(look: String) -> Array:
	if look == "coin" or not CoinKinds.FACE.has(look):
		return [_coin_mat, _coin_face_mat]
	if not _coin_looks.has(look):
		var face: Color = CoinKinds.FACE[look]
		var rim := _coin_mat.duplicate() as ShaderMaterial
		rim.set_shader_parameter(&"base", Vector3(face.r, face.g, face.b) * 1.08)
		var top := _coin_face_mat.duplicate() as ShaderMaterial
		top.set_shader_parameter(&"base", Vector3(face.r, face.g, face.b))
		_coin_looks[look] = [rim, top]
	return _coin_looks[look]


## `sp`'s look is its "icon" meta (a coin sheet: CoinKinds); a blue coin's outline (coin_ghost) never has a model.
static func coin_model(sp: Sprite3D, on: bool) -> void:
	if not is_instance_valid(sp):
		return
	var look := str(sp.get_meta(&"icon", "coin"))
	if look == CoinKinds.GHOST:
		on = false
	var have := sp.get_node_or_null("Coin3D") as Node3D
	if have != null and on and str(have.get_meta(&"look", "coin")) != look:  # (a blue coin switched on or off)
		have.free()
		have = null
	if on and have == null:
		if _coin_mesh == null:
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.3
			cyl.bottom_radius = 0.3
			cyl.height = 0.075
			cyl.radial_segments = 28
			cyl.rings = 1
			_coin_mesh = cyl
			var face := CylinderMesh.new()
			face.top_radius = 0.2
			face.bottom_radius = 0.2
			face.height = 0.095
			face.radial_segments = 24
			face.rings = 1
			_coin_face = face
			var sh := Shader.new()
			sh.code = COIN_SHADER
			_coin_mat = ShaderMaterial.new()
			_coin_mat.shader = sh
			_coin_face_mat = ShaderMaterial.new()
			_coin_face_mat.shader = sh
			_coin_face_mat.set_shader_parameter(&"base", Vector3(0.95, 0.62, 0.12))
			_coin_face_mat.set_shader_parameter(&"glint_speed", 0.55)
			_coin_mat.next_pass = InkLines.hull()  # (an ink line round the rim, as the coin icon's)
		var holder := Node3D.new()
		holder.name = "Coin3D"
		holder.set_meta(&"look", look)
		sp.add_child(holder)
		var mats := _coin_look_mats(look)
		if look == CoinKinds.RED:
			holder.scale = Vector3.ONE * 1.2  # (a bit bigger: worth five)
		for part: Array in [[_coin_mesh, mats[0]], [_coin_face, mats[1]]]:
			var mi := MeshInstance3D.new()
			mi.mesh = part[0]
			mi.material_override = part[1]
			mi.rotation.x = PI * 0.5  # (its faces to the front)
			# (the rim only: the face sits inside it, so its shadow is the same - one shadow draw a coin, not two)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part[0] == _coin_mesh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mi)
		Vfx.ambient(holder, "chest")  # (and a twinkle now and then)
		have = holder
	elif not on and have != null:
		have.queue_free()
		have = null
	sp.layers = 0 if have != null else 1


## A chest's 3D model (PropModels "chest_<tier>") in its holder, the sprites hidden; or (off) back to them.
static func chest_model(c: Dictionary, on: bool) -> void:
	var holder: Node3D = c.node
	if not is_instance_valid(holder):
		return
	if on and c.model == null:
		var m := BossModel.new("chest_" + str(c.tier))
		holder.add_child(m)
		m.face_now(Vector3(0, 0, 1))  # (its front to the camera)
		m.play("opened" if bool(c.opened) else "idle", 0.0)
		c.model = m
	elif not on and c.model != null:
		if is_instance_valid(c.model):
			(c.model as Node3D).queue_free()
		c.model = null
	for k in ["lid", "body"]:
		if c.get(k) != null and is_instance_valid(c[k]):
			(c[k] as Sprite3D).layers = 0 if on else 1


static func build(parent: Node3D, m: MapData, state := {}) -> Dictionary:
	var unlocked: Callable = state.get("unlocked", func(_n: Dictionary) -> bool: return true)
	var cleared: Callable = state.get("cleared", func(_n: Dictionary) -> bool: return false)
	var medal: Callable = state.get("medal", func(_k: String, _i: int) -> bool: return false)
	var taken: Callable = state.get("taken", func(_k: String) -> bool: return false)
	var collide: bool = state.get("collide", true)
	var out := {"blocks": [], "coins": [], "interactives": [], "medals": {}, "doors": {}, "chests": [], "enemies": [], "things": [], "props": [], "portals": [], "crowns": [],
		"arenas": [], "crumbles": [], "loose": []}
	var chunked: bool = state.get("chunked", false)  # (the World Editor: terrain in chunks it rebuilds one by one)
	var t := {"mesh": terrain_chunks(m), "body": null} if chunked else terrain(m, collide, Rect2i(), true, SHORES)
	HitchLog.mark("  build: terrain()")
	if not chunked and SPLIT_LAND:  # (drawn in regions, so what's off screen is culled; its collision stays whole)
		t.mesh = land_regions(t)
		(t.mesh as Node3D).name = "TerrainMesh"
	HitchLog.mark("  build: split_regions")
	always_drawn(t.mesh)
	parent.add_child(t.mesh)
	var occ := ground_occluder(m)
	if occ != null:
		parent.add_child(occ)
	HitchLog.mark("  build: occluder")
	var tufts := grass(m)
	if tufts != null:
		parent.add_child(tufts)
	if t.body != null:
		t.body.name = "Terrain"
		parent.add_child(t.body)
	for z in m.depth:  # (each crumble cell: its own slab, that gives way - MapGrounds)
		for x in m.width:
			if m.is_crumble(x, z):
				out.crumbles.append(crumble_slab(parent, m, Vector2i(x, z), collide))
	HitchLog.mark("  build: terrain, grass, crumbles")
	var sea := water(m)
	always_drawn(sea)
	parent.add_child(sea)
	var pools := pool_water(m)
	if pools != null:
		always_drawn(pools)
		parent.add_child(pools)
	if SHORES and not chunked:  # (the coast and the pools' banks, smooth: MapShores)
		var shores := MapShores.build(m, _chunk_sea[2] if not _chunk_sea.is_empty() and _chunk_sea[0] == m else null)
		if shores != null:
			always_drawn(shores)
			parent.add_child(shores)
	elif pools != null:
		var shore := pool_shore(m)
		if shore != null:
			parent.add_child(shore)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solids: StaticBody3D = null
	if collide:
		solids = StaticBody3D.new()
		solids.set_meta(&"fixed", true)  # (its shapes never move: MapCollide files them by cell once)
		parent.add_child(solids)

	# the trails between the places: a haze of light along the roads (MapTrails)
	var trails := MapTrails.build(m, unlocked, state.get("fresh", {}))
	out.trails = trails
	out.places = {}  # node id -> {parts, label} (the unlock scene: WorldMap)
	if trails != null:
		parent.add_child(trails)

	HitchLog.mark("  build: water, pools")
	for n: Dictionary in m.nodes:
		var c := m.node_cell(n)
		var top := m.cell_top(c)
		var type := str(n.get("type", ""))
		var open: bool = unlocked.call(n)
		var before := parent.get_child_count()
		var ns := node_scale(m, type)  # (the open islands: places as big as places, next to you)
		match type:
			"level":
				# a themed doorway on its doorstep (EntranceModels): the step as wide as the node, never taller (you
				# still step up onto it), the house on its back half solid, so players stand in front of its door
				var boss := bool(n.get("boss", false))
				var door := EntranceModels.LOCKED if not open else (EntranceModels.CLEARED if cleared.call(n) else EntranceModels.OPEN)
				var way_in := EntranceModels.instance(m.theme, not has_tiles(str(n.get("level", ""))), boss, door)
				var sink := EntranceModels.DAIS_H * (ns - 1.0)  # (grown: sunk so the step stays DAIS_H high)
				way_in.scale = Vector3.ONE * ns
				way_in.position = top - Vector3(0, sink, 0)
				parent.add_child(way_in)
				if not open:
					hang_padlock(way_in, boss)
				out.doors[n.get("id", "")] = way_in  # (its door swings as someone goes in: WorldMap._tick_door)
				box_collider(solids, top + Vector3(0, 0.225, 0), Vector3(1.95 * ns, 0.45, 1.95 * ns))
				var house_box := EntranceModels.solid(boss)
				box_collider(solids, way_in.position + house_box.get_center() * ns, house_box.size * ns)
				var over := EntranceModels.height(boss) * ns - sink  # (the crowns and the label float over its roof)
				label(parent, top + Vector3(0, maxf(3.5 * ns, over + 0.9 * sqrt(ns)), 0.1), str(n.get("id", "")) if open else "?", int(48 * sqrt(ns)))
				var medals: Array[Sprite3D] = []
				var key := str(n.get("level", ""))
				for i in 3:
					var sp := Sprite3D.new()
					sp.texture = Art.crown_icon(i + 1)
					sp.pixel_size = 0.012 * sqrt(ns)
					sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
					sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					sp.position = top + Vector3((i - 1) * 0.45 * sqrt(ns), maxf(2.15 * ns, over + 0.25 * sqrt(ns)), 0.1)
					sp.modulate = Color.WHITE if medal.call(key, i + 1) else Color(0.2, 0.2, 0.25, 0.75)
					sp.visible = open
					parent.add_child(sp)
					medals.append(sp)
				out.medals[n.get("id", "")] = medals
			"start":
				if m.open_all and m.arrive_portal:  # (came in from a 2D level: through a portal, as they'll leave)
					var way_in := portal(parent, top, _towards(m, top, "pipe"), m.theme)
					way_in.set_meta("start", true)
					out.portals.append(way_in)
				elif not m.extra.has("game"):  # (a party game's arena: no Start pad in the middle of the fight)
					if m.has_relief():  # (an open island: its own themed spawn platform, where fast travel lands too)
						spawn_platform(parent, solids, top, m.theme)
						label(parent, top + Vector3(0, 2.6, 0.3), "START", 44)
					else:
						pedestal(st, top, 1.4 * ns, 0.15)
						label(parent, top + Vector3(0, 1.0 * ns, 0.3), "START", int(38 * sqrt(ns)))
			"house", "minigame":
				var kind := PlaceModels.kind_of(n)
				var called := PlaceModels.name_of(n)
				if kind == "shop":  # (a sprout's travelling stall, its wares on show: shop_stall)
					var stall := Node3D.new()
					stall.name = "ShopStall"
					stall.position = top
					var sk := ns * STALL_SCALE
					stall.scale = Vector3.ONE * sk
					var turns := stall_facing(m, c, sk)  # (its open front to the land, a quarter turn at a time)
					stall.rotation.y = turns * PI * 0.5
					stall.set_meta(&"turns", turns)
					parent.add_child(stall)
					shop_stall(stall, m.theme, c.x * 7919 + c.y * 104729 + 17)  # (its own keeper and wares: from its spot)
					MapFaith.merge_parts(stall, stall.find_children("*", "", true, false).filter(func(x: Node) -> bool: return x is PlaceModels.Keeper), true)
					for b: Array in STALL_SOLIDS:  # (square boxes, turned with it: MapCollide's boxes never turn)
						stall_collider(solids, top, sk, turns, b[0], b[1])
					label(parent, top + Vector3(0, 2.75 * sk, 0), str(HOUSE_NAMES.get(kind)) if open else "?", int(34 * sqrt(ns)))
					_place_done(out, parent, before, n, open)
					continue
				# a casino, someone's stand, a heart house, a party game's hut: PlaceModels, each its own
				var look := PlaceModels.look_at(m, n)
				var way := stall_facing(m, c, ns)
				var place := PlaceModels.build(kind, m.theme, look, c.x * 7919 + c.y * 104729 + 17)
				place.position = top
				place.scale = Vector3.ONE * ns
				place.rotation.y = way * PI * 0.5
				parent.add_child(place)
				PlaceModels.add_solids(solids, top, ns, way, kind, look)
				label(parent, top + Vector3(0, PlaceModels.height(kind, look) * ns, 0), called if open else "?", int(34 * sqrt(ns)))
			"pipe":
				if m.open_all:  # a 3D section's way back to its 2D level: a portal (2D <-> 3D is always a portal)
					out.portals.append(portal(parent, top, _towards(m, top, "start"), m.theme))
					label(parent, top + Vector3(0, PORTAL_H + 0.55, 0), "Back to the level", 30)
				elif str(n.get("kind", "")) == "bridge":  # (the far end of a bridge: an arch to walk under, its sign)
					var inward := Vector3(m.width * CELL * 0.5 - top.x, 0, m.depth * CELL * 0.5 - top.z)
					var across := Vector3(0, 0, 1) if absf(inward.x) > absf(inward.z) else Vector3(1, 0, 0)  # (along the bridge's width)
					crossing(parent, top, across, open)
					for side in [-1.0, 1.0]:
						box_collider(solids, top + across * side * 2.2 + Vector3(0, 1.7, 0), Vector3(0.5, 3.4, 0.5))
					label(parent, top + Vector3(0, 4.4, 0), pipe_label(n) if open else "?", 40)
				else:  # (island to island: a cut log of the world's own tree, WorldTrees)
					var pipe_at := Node3D.new()
					pipe_at.position = top
					pipe_at.scale = Vector3(ns, 1.0, ns)  # (wider, not taller: you can still hop on it)
					parent.add_child(pipe_at)
					WorldTrees.log_pipe(pipe_at, Vector3.ZERO, m.theme, open)
					cylinder_collider(solids, top + Vector3(0, 0.54, 0), 0.66 * ns, 1.08)  # solid; you can stand on it
					label(parent, top + Vector3(0, 2.0 * sqrt(ns), 0), pipe_label(n) if open else "?", int(34 * sqrt(ns)))
		_place_done(out, parent, before, n, open)

	var tex_q := block_textures(m.theme)
	var i := 0
	var statics := Node3D.new()  # (the props that never move: merged into one mesh in a browser, merge_static)
	statics.name = "StaticProps"
	parent.add_child(statics)
	var loose := Node3D.new()  # (the props you can pick up and throw: MapCarry moves them, never merged)
	loose.name = "LooseProps"
	parent.add_child(loose)
	var lift: bool = state.get("loose", true)
	HitchLog.mark("  build: nodes and paths")
	for p: Dictionary in m.props + m.entity_props():  # (and the Decor pieces: an Island Prop, a Scenery picture)
		var c := m.node_cell(p)
		var top := m.cell_top(c)
		var key := "%s#%d" % [m.path, i]
		i += 1
		var gs := grow_scale(m, str(p.get("type", "")), c)  # (the open islands: trees as tall as trees, next to you)
		if gs != 1.0:  # (on a slope: standing at its low side, the trunk into the hill, never floating off it)
			var k := m.corners(c.x, c.y)
			top.y = minf(minf(k[0], k[1]), minf(k[2], k[3])) * STEP
		var heft := MapCarry.heft(str(p.get("type", "")), gs) if lift else -1.0
		if heft > 0.0:  # (light enough to lift: its own model, no fixed box; MapCarry is its box)
			var hold := Node3D.new()
			hold.name = "Loose%d" % out.loose.size()
			hold.position = top
			loose.add_child(hold)
			_loose_model(hold, p, m, c, gs)
			out.loose.append({"type": str(p.type), "node": hold, "at": top, "weight": heft,
				"size": MapCarry.size_of(str(p.type), gs, bool(p.get("across", false)))})
			continue
		match str(p.get("type", "")):
			"tree":
				tree(_holder(statics, top, gs, c), Vector3.ZERO, c, m.theme)
				box_collider(solids, top + Vector3(0, 0.6 * gs, 0), Vector3(0.45, 1.2, 0.45) * Vector3(gs * 0.7, gs, gs * 0.7))
			"pine":
				pine(_holder(statics, top, gs, c), Vector3.ZERO, c, m.theme)
				box_collider(solids, top + Vector3(0, 0.6 * gs, 0), Vector3(0.45, 1.2, 0.45) * Vector3(gs * 0.7, gs, gs * 0.7))
			"world_tree", "grove_tree":  # (the world's own tree, grown: WorldTrees)
				var giant := str(p.type) == "world_tree"
				var k := m.corners(c.x, c.y)
				top.y = minf(minf(k[0], k[1]), minf(k[2], k[3])) * STEP  # (its roots into the slope's low side)
				var grown := WorldTrees.grown(m.theme, giant, c)
				grown.position = top
				statics.add_child(grown)
				var tr := WorldTrees.grown_trunk(m.theme, giant)
				cylinder_collider(solids, top + Vector3(0, tr.y * 0.5, 0), tr.x * 1.05, tr.y)
				if giant:  # (its way up: shelves round the trunk to the nest on top, where the world's crown sits)
					var way := WorldTrees.climb_mesh(m.theme, c)
					way.position = top
					statics.add_child(way)
					for step: Array in WorldTrees.climb(m.theme, c):
						var r: float = step[1]
						cylinder_collider(solids, top + (step[0] as Vector3) - Vector3(0, 0.18, 0), r * 0.92, 0.4)
			"rock":
				var boulder := TreeModels.instance("rock", m.theme, c)  # (a lumpy stone, not a box)
				_holder(statics, top, gs, c).add_child(boulder)
				box_collider(solids, top + Vector3(0, 0.3 * gs, 0), Vector3(0.95, 0.6, 0.8) * gs)
			"hedge":  # (leaves: walked through, as a bush - no box)
				var hedge := _holder(statics, top, 1.0, c)
				for k in 3:  # (three bushes squeezed into a row: a hedge with leaves)
					var b := TreeModels.instance("bush", m.theme, c + Vector2i(k, 0))
					b.position = Vector3(-0.65 + k * 0.65, 0, 0)
					b.scale = Vector3(1.6, 1.5, 2.3)
					hedge.add_child(b)
			"bush":
				bush(_holder(statics, top, gs, c), Vector3.ZERO, m.theme, c)  # (leaves: walked through, no box)
			"palm":
				palm(_holder(statics, top, gs, c), Vector3.ZERO, c)
				box_collider(solids, top + Vector3(0, 0.6 * gs, 0), Vector3(0.4, 1.2, 0.4) * Vector3(gs * 0.7, gs, gs * 0.7))
			"cactus":
				cactus(_holder(statics, top, gs, c), Vector3.ZERO)
				box_collider(solids, top + Vector3(0, 0.6 * gs, 0), Vector3(0.45, 1.2, 0.45) * gs)
			"mushroom":
				mushroom(_holder(statics, top, gs, c), Vector3.ZERO, c)
				box_collider(solids, top + Vector3(0, 0.33 * gs, 0), Vector3(0.3, 0.66, 0.3) * gs)  # (its stem, and its cap: walked under, stood on)
				box_collider(solids, top + Vector3(0, 0.75 * gs, 0), Vector3(0.84, 0.22, 0.84) * gs)
				spire_collider(solids, top, 0.42 * gs, 0.86 * gs, MUSH_B * gs + MUSH_H * gs)
			"crystal":
				crystal(_holder(statics, top, gs, c), Vector3.ZERO, c)
				box_collider(solids, top + Vector3(0, 0.5 * gs, 0), Vector3(0.7, 1.0, 0.7) * gs)
			"fence":
				var across := bool(p.get("across", false))
				fence(statics, top, across)
				box_collider(solids, top + Vector3(0, 0.35, 0), Vector3(0.15, 0.7, 2.0) if across else Vector3(2.0, 0.7, 0.15))
			"lamp":
				lamp(statics, top)
				box_collider(solids, top + Vector3(0, 0.7, 0), Vector3(0.2, 1.4, 0.2))
			"hay":
				hay(statics, top, c)
				box_collider(solids, top + Vector3(0, 0.36, 0), Vector3(1.0, 0.72, 0.8))
			"coop":
				coop(statics, top, float(p.get("turn", 0)))
				var ct := int(p.get("turn", 0))
				box_collider(solids, top + _quarter(Vector3(0, 0.55, -0.1), ct), Vector3(1.3, 1.1, 1.0) if ct % 2 == 0 else Vector3(1.0, 1.1, 1.3))
				gable_collider(solids, top + _quarter(Vector3(0, 0, -0.08), ct), Vector2(0.75, 0.52), 1.065, 1.435, ct)
			"banner":
				banner(parent, top, c)
				box_collider(solids, top + Vector3(0, 1.1, 0), Vector3(0.16, 2.2, 0.16))
			"grave":
				var words := str(p.get("text", ""))
				grave(statics, top, words)
				box_collider(solids, top + Vector3(0, 0.45 if words != "" else 0.35, 0), Vector3(1.0 if words != "" else 0.7, 0.9 if words != "" else 0.7, 0.3))
			"sign":
				signpost(parent, top, str(p.get("text", "")))
				box_collider(solids, top + Vector3(0, 0.6, 0), Vector3(0.9, 1.2, 0.15))
			"flower":  # (a wildflower, modelled: kind and colour by its cell, as its 2D ink sprite - FlowerModels)
				var fl := FlowerModels.instance(c)
				fl.position = top
				statics.add_child(fl)
			"snowman", "decor":
				# "decor": any of the theme's level scenery sprites (pic = 0-5)
				var sp := Sprite3D.new()
				sp.texture = Art.tile_texture(m.theme, "decor_%d" % decor_pic(p))
				sp.set_meta(&"tile", [m.theme, "decor_%d" % decor_pic(p)])
				sp.pixel_size = 0.02
				sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				sp.position = top + Vector3(0, 0.6, 0)
				parent.add_child(sp)
			"block":
				var used: bool = taken.call(key)
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.95, 0.95, 0.95)
				mi.mesh = bm
				# (its light-blue border and eye slowly fading round the rainbow while it's fresh: Rainbow)
				var mat := Rainbow.box_material(tex_q[1] if used else tex_q[0])  # (opened or not: its rim in the colour of the moment)
				mi.material_override = mat
				# Shadow for depth
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				# underside BLOCK_GAP above the ground: walk under it, bump it from below, jump on top
				var y := top.y + BLOCK_GAP + 0.475 + float(p.get("height", 0)) * STEP
				mi.position = Vector3(top.x, y, top.z)
				parent.add_child(mi)
				box_collider(solids, Vector3(top.x, y, top.z), Vector3(0.95, 0.95, 0.95))  # a solid platform
				out.blocks.append({"node": mi, "key": key, "used": used, "base_y": y, "bump": 0.0, "mat": mat, "tex": tex_q,
					"power": str(p.get("power", ""))})
			"coin":
				if taken.call(key):
					continue
				var sp := Sprite3D.new()
				var look := CoinKinds.ordinary(c.x, c.y)  # (gold, silver or bronze by its cell; now and then red)
				sp.texture = Art.icon(look)
				sp.set_meta(&"icon", look)
				sp.pixel_size = 0.03
				sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				sp.position = top + Vector3(0, 0.6, 0)
				parent.add_child(sp)
				out.coins.append({"node": sp, "key": key, "kind": "coin", "look": look})

	if MapScreen.LAYOUT.has(str(m.path)):  # every island: a wooden cross on its highest free spot, for Jesus Christ
		var hill := hilltop(m)
		if hill.x >= 0:
			var at := m.cell_top(hill)
			cross(statics, at, Scripture.short_for(str(m.path)))
			box_collider(solids, at + Vector3(0, 1.3, 0), Vector3(0.3, 2.6, 0.3))
			parent.add_child(Glory.new(at))  # (its soft golden light and doves: moving, so not merged into the statics)
	FlowerModels.disk_write()  # (what was built for the first time: kept for the next visit)
	if MERGE_STATICS or bool(state.get("merge", false)):
		HitchLog.mark("  build: props placed")
		decoding(true)
		merge_static(statics)
		HitchLog.mark("    merge_static done")
		var holds: Array[Node3D] = []  # (the loose ones too, while they lie where they grew: LooseMerge)
		for h in loose.get_children():
			holds.append(h as Node3D)
		LooseMerge.build(loose, holds)
		decoding(false)
		HitchLog.mark("  build: props merged")
	var seeds_laid := int(state.get("seed_base", 0))
	for entity_index in m.entities.size():
		var entity: Dictionary = m.entities[entity_index]
		var type := str(entity.get("type", ""))
		var info: Dictionary = Catalog.TYPES.get(type, {})
		if info.is_empty():
			push_warning("MapBuilder: unknown map entity type '%s'" % type)
			continue
		if type.begins_with("party_") and not chunked:
			continue  # (a party world's piece: MapGame takes it in; only the Island Editor shows it)
		var c := m.node_cell(entity)
		if not m.in_bounds(c.x, c.y):
			push_warning("MapBuilder: entity '%s' is outside the map at %s" % [type, str(c)])
			continue
		var texture := Catalog.icon(type, m.theme)
		var crown := type == "secret_hat" and str(entity.get("hat", "")).begins_with("crown_")  # (a world's own crown)
		if crown and Hats.index_of(str(entity.hat)) >= 0:
			texture = Hats.texture(Hats.index_of(str(entity.hat)))
		var crown_hat := Hats.index_of(str(entity.hat)) if crown else -1
		if type == "medal":  # (a crown to find - an island's, a 3D level part's: gold, silver or bronze, turning)
			var tier := clampi(int(entity.get("n", 1)), 1, 3)
			texture = Art.crown_icon(tier)
			crown_hat = Hats.index_of("crown_" + Session.CROWN_TIERS[tier - 1])
			crown = crown_hat >= 0
		if type == "powerup":
			texture = PowerLooks.icon(str(entity.get("kind", "speed")))
		var seed_kind: String = SeedModels.kind_for(m) if type == "seed" else ""
		if seed_kind != "" and Art.has_sprite("seed_" + seed_kind):
			texture = Art.icon("seed_" + seed_kind)  # (its island's own seed: the acorn, the pinecone...)
		if type == "guide" and Art.has_sprite("guide_" + str(entity.get("skin", "green"))):
			texture = Art.icon("guide_" + str(entity.get("skin", "green")))  # (each guide in its own skin)
		if type == "mount":
			texture = Art.icon("mount_" + MapProps.mount_kind(entity, m.theme))  # (its world's mount)
		if texture == null:
			push_warning("MapBuilder: entity '%s' has no preview texture" % type)
			continue
		var elevation := clampi(int(entity.get("elevation", m.height_at(c.x, c.y))), MapData.MIN_HEIGHT, MapData.MAX_HEIGHT)
		var top := m.cell_top(c)
		if elevation != m.height_at(c.x, c.y) or not m.has_land(c.x, c.y):
			top.y = (elevation + m.cell_relief(c.x, c.y)) * STEP  # (set on purpose above or below: there; else on the ground, slope and all)
		if crown and bool(entity.get("on_tree", false)):  # (a world's crown up in its giant's nest)
			var nest: Variant = tree_nest(m)
			if nest is Vector3:
				top = nest
		var at_v: Variant = entity.get("at")
		if at_v is Array and (at_v as Array).size() == 3:  # (a party arena's, from its 2D level: right where it was)
			top = Vector3(float(at_v[0]), float(at_v[1]), float(at_v[2]))
		if type == "chest":
			var ckey := "%s#entity#%d" % [m.path, entity_index]
			out.chests.append(chest(parent, top, str(entity.get("tier", "auto")), ckey, taken.call(ckey), m.theme))
			continue
		if type in ["coin", "powerup", "red_coin", "green_coin", "blue_coin"]:
			var key := "%s#entity#%d" % [m.path, entity_index]
			var coinish := type != "powerup"
			if type == "green_coin" or type == "blue_coin":
				key = ""  # (a green coin found shows see-through instead: WorldMap; blue ones come back each visit)
			elif taken.call(key):
				continue
			var look := ""
			match type:
				"coin":
					look = str(entity.get("look", ""))
					if not (look in CoinKinds.LOOKS or look == CoinKinds.RED):
						look = CoinKinds.ordinary(c.x, c.y)
				"red_coin":
					look = CoinKinds.RED
				"green_coin":
					look = CoinKinds.GREEN
				"blue_coin":
					look = CoinKinds.GHOST  # (an outline until its switch)
			var pickup := Sprite3D.new()
			pickup.name = "MapEntity_%s" % type
			pickup.texture = Art.icon(look) if coinish else texture
			if coinish:
				pickup.set_meta(&"icon", look)
			pickup.pixel_size = (0.03 if coinish else 0.02) * float(info.get("scale_3d", 1.0))
			pickup.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			pickup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			pickup.position = top + Vector3(0, 0.6, 0)
			parent.add_child(pickup)
			var kind := {"red_coin": "coin", "green_coin": "green", "blue_coin": "blue"}.get(type, type) as String
			out.coins.append({"node": pickup, "key": key, "kind": kind, "power": str(entity.get("kind", "speed")), "look": look,
				"n": clampi(int(entity.get("n", 1)), 1, CoinKinds.GREEN_PER_PLACE), "set": int(entity.get("set", 1)), "on": false})
			continue
		if MapEnemies.is_enemy(type):
			var foe_key := "%s#entity#%d" % [m.path, entity_index]
			if not (type.begins_with("boss_") and taken.call(foe_key)):  # (a boss stays beaten)
				var foe := MapEnemies.make_sprite(type, m.theme)
				foe.position = top
				parent.add_child(foe)
				out.enemies.append({"node": foe, "type": type, "top": top, "entity": entity, "key": foe_key})
			continue
		if type in ["island_prop", "scenery", "hub_place"]:  # (built with the props / a named place: nothing of their own)
			continue
		var thing_key := "%s#entity#%d" % [m.path, entity_index]
		var seed_n := 0
		if type == "seed":  # (found once: gone after. One with no number of its own takes the next)
			seeds_laid += 1
			seed_n = clampi(int(entity.get("n", seeds_laid)), 1, Seeds.MOST)
			out.seeds = int(out.get("seeds", 0)) + 1
			if (state.get("seed", func(_n: int) -> bool: return false) as Callable).call(seed_n):
				continue
		elif type in MapThings.ONCE and taken.call(thing_key):
			continue
		var sprite := Sprite3D.new()
		sprite.name = "MapEntity_%s" % type
		sprite.texture = texture
		sprite.pixel_size = 0.045 if crown else MapEnemies.PIXEL * float(info.get("scale_3d", 1.0))
		if crown:
			Vfx.ambient(sprite, "secret_hat")  # (it twinkles: something worth climbing for)
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED if bool(info.get("billboard", true)) else BaseMaterial3D.BILLBOARD_DISABLED
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.position = top + Vector3(0, 0.65, 0)
		if seed_kind != "":
			sprite.set_meta(&"seed_n", seed_n)
			sprite.set_meta(&"seed_kind", seed_kind)  # (MapProps' model of it, MapThings' show when it's found)
		if type == "scroll":  # (its own model, rolled up, as the islands' are)
			sprite.add_child(MapFaith.scroll_model(MapFaith.level_place(str(state.get("verses", m.path)), clampi(int(entity.get("n", 1)), 1, 8))))
			sprite.layers = 0
		parent.add_child(sprite)
		if type == "warp":  # (a warp pad: a little Start pad, its picture hidden - warp_pad)
			sprite.layers = 0
			var pad := warp_pad(m.theme)
			pad.position = Vector3(0, -0.65, 0)
			sprite.add_child(pad)
		if type == "heart":  # (a 1-UP: a crystal heart in a rainbow rim, its picture hidden - Rainbow.heart)
			sprite.layers = 0
			var gem := Rainbow.heart()
			gem.position = Vector3(0, 0.1, 0)
			sprite.add_child(gem)
		if crown:  # an island's crown: in 3D (its themed model, turning) with the Items style 3D, else its picture
			out.crowns.append({"node": sprite, "hat": crown_hat})
			crown_look(sprite, crown_hat, Styles.models("items"))
		if type == "captive":  # (the sprout waiting inside, behind the bars)
			var pet := Sprite3D.new()
			pet.texture = Art.icon("sprout_v%d" % MapProps.captive_variant(entity, c))
			pet.pixel_size = 0.012
			pet.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			pet.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			pet.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			pet.position = Vector3(0, -0.14, -0.06)
			sprite.add_child(pet)
		if MapThings.is_thing(type):
			out.things.append({"node": sprite, "type": type, "top": top, "entity": entity, "key": thing_key})
		if type == "arena":  # (a boss arena: MapArenas puts up its walls)
			out.arenas.append({"node": sprite, "entity": entity, "cell": c})
		if type in MapProps.TYPES:
			out.props.append({"node": sprite, "type": type, "top": top, "entity": entity, "cell": c})
		if type in ["spring", "bumper", "fan", "geyser"]:
			out.interactives.append({"node": sprite, "type": type, "position": top, "entity": entity,
				"cooldown": 0.0, "timer": maxf(float(entity.get("period", 3.0)), 0.1), "active": 0.0})

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = atlas_material()
	parent.add_child(mi)
	HitchLog.mark("  build: entities")
	return out


## The floor of the nest on top of the island's giant (its world_tree), or null without one.
static func tree_nest(m: MapData) -> Variant:
	for p: Variant in m.props:
		if p is Dictionary and str(p.get("type", "")) == "world_tree" and p.get("cell") is Array:
			var c := Vector2i(int(p.cell[0]), int(p.cell[1]))
			var foot := m.cell_top(c)
			var k := m.corners(c.x, c.y)
			foot.y = minf(minf(k[0], k[1]), minf(k[2], k[3])) * STEP
			return foot + Vector3(0, float(WorldTrees.measure(m.theme, true, c).perch) + 0.1, 0)
	return null


## An island's crown (a secret_hat with a world's crown) as a 3D model: that hat's own 3D pieces (Hats.parts_3d,
## shaded as the hats are), CROWN_SIZE across, turning slowly and bobbing. Null when the hat has no pieces.
const CROWN_SIZE := 0.85


## `green`: the green crown (ten green coins' prize: CoinKinds) - this crown's gold made green.
static func crown_model(hat: int, green := false) -> Node3D:
	var id := Hats.id_of(hat)
	if BossModel.has_model(id) and not green:  # (the world crowns' own models: PropModels "crown_meadow"...)
		var holder := Node3D.new()
		holder.name = "Crown3D"
		var m := BossModel.new(id)
		holder.add_child(m)
		holder.scale = Vector3.ONE * 1.3  # (a find worth climbing for: a bit bigger than a pet)
		m.position = Vector3(0, -0.3, 0)
		var turn := holder.create_tween().set_loops()
		turn.tween_property(holder, "rotation:y", TAU, 3.2).from(0.0)
		var hover := holder.create_tween().set_loops()
		hover.tween_method(func(t: float) -> void: m.play("idle", 1.0 / 60.0), 0.0, 1.0, 1.0)
		return holder
	var pieces := Hats.parts_3d(hat)
	if pieces.is_empty():
		return null
	var spin := Node3D.new()
	spin.name = "Crown3D"
	var body := Node3D.new()
	spin.add_child(body)
	var box := AABB()
	var first := true
	for pc: Array in pieces:
		var b: AABB = (pc[0] as Mesh).get_aabb()
		box = b if first else box.merge(b)
		first = false
	var across := maxf(maxf(box.size.x, box.size.z), 0.01)
	var k := CROWN_SIZE / across
	for pc: Array in pieces:  # (its ink line in its own units: a figure's hat's, scaled with it)
		var mi := MeshInstance3D.new()
		mi.mesh = pc[0]
		var col: Color = pc[1]  # (its main colour: the art's own colours are in its vertices, so the tint's white...)
		var tint := Color.WHITE
		if green and col.s > 0.3 and col.h > 0.05 and col.h < 0.2:  # (...but the gold turns green; the gems stay)
			var to := Color.from_hsv(0.36, col.s, col.v * 0.85)
			tint = Color(to.r / maxf(col.r, 0.05), to.g / maxf(col.g, 0.05), to.b / maxf(col.b, 0.05))
		mi.material_override = RigModel.gear_tinted(RigModel.Context.MAP, k, tint, true)
		body.add_child(mi)
	body.scale = Vector3.ONE * k
	body.position = -box.get_center() * k  # (turning round its own middle)
	var tw := spin.create_tween().set_loops()
	tw.tween_property(spin, "rotation:y", TAU, 3.2).from(0.0)
	var bob := spin.create_tween().set_loops()
	bob.tween_property(spin, "position:y", 0.08, 0.9).from(-0.04).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(spin, "position:y", -0.04, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return spin


const SHADE_TINT := Color(0.62, 0.55, 0.86)  # (environment(): the shade's cool plum lean)


## The map's sky, ambient light and sun for a theme: [WorldEnvironment, DirectionalLight3D]. The sky is
## the map's own `skybox` (SkyBoxes) if it has one, else its theme's.
## Lit like the levels (the world map adds their vignette too): a
## low, warm key light in the theme's sun colour against cool, dim sky light for
## contrast, long soft shadows, contact shadows (SSAO), filmic tone mapping, bloom
## and the theme's grading (Lighting.THEMES). On desktop, the full-screen ink pass too (InkLines.edge_pass):
## [WorldEnvironment, DirectionalLight3D, MeshInstance3D].
static func environment(theme: String, skybox := "") -> Array[Node]:
	var env := Environment.new()
	var sky: Array = Art.theme_info(theme).get("sky", ["#5aa0f0", "#cfe8ff"])
	var sky_id := SkyBoxes.id_for(theme, skybox)
	var custom := SkyBoxes.material(sky_id)
	var s := Sky.new()
	if custom != null:
		s.sky_material = custom
		s.radiance_size = Sky.RADIANCE_SIZE_32  # (it moves - clouds, stars - so it's redrawn often: kept small)
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	else:  # "plain": the theme's two colours
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(sky[0])
		sky_mat.sky_horizon_color = Color(sky[1])
		sky_mat.ground_horizon_color = Color(sky[1]).darkened(0.1)
		sky_mat.ground_bottom_color = Color(sky[0]).darkened(0.4)
		s.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var night := theme == "haunt"  # moonlit: dim, cold light
	var alien := theme == "alien"  # starlit, with a green glow
	var look: Dictionary = Lighting.THEMES.get(theme, Lighting.THEMES.meadow)
	var cine: bool = Session.settings.get("lighting", true)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = bool(Session.settings.get("shadows", true))  # (Graphics: Low turns them off)
	sun.directional_shadow_max_distance = 80.0
	if LITE_SHADOWS:  # (a browser: the shadow casters drawn twice, not four times)
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if Session.phone_web():  # (a phone: once, and only as far as the view reaches - half the shadow pass's
		# draws, the biggest cost on an island; resolution and the 3D models stay as they are)
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 50.0
	var we := WorldEnvironment.new()
	we.environment = env
	if not cine:  # the Lighting setting off: the plain, cheap look
		env.ambient_light_color = Color(sky[1]).lerp(Color.WHITE, 0.3)
		env.ambient_light_energy = 0.7 if night else (0.8 if alien else 0.55)
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.adjustment_enabled = true
		env.adjustment_saturation = 1.2
		env.adjustment_contrast = 1.08
		sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(-35), 0)
		sun.light_energy = 0.55 if night else (0.85 if alien else 1.0)
		sun.light_color = Color(0.7, 0.68, 1.0) if night else (Color(0.8, 1.0, 0.88) if alien else Color.WHITE)
		sun.shadow_opacity = 0.75
		return [we, sun]
	var sun_color: Color = (look.get("sun_color", Color(1.0, 0.93, 0.8)) as Color).lerp(Color.WHITE, 0.45)  # warms, never dyes
	# key: low, warm, from the camera's side: fronts lit, long shadows falling away up the
	# screen; fill: the sky's cool colour, dim
	sun.rotation = Vector3(deg_to_rad(-46), deg_to_rad(-35), 0)
	sun.light_color = sun_color
	sun.light_energy = 0.95 if night else (1.05 if alien else 1.25)
	sun.shadow_opacity = 0.92
	sun.shadow_blur = 1.6
	# (the shade's light leans cool and a little plum - the ink sheets' shadows hue-shift toward #3a2244 - against
	# the warm sun, so lit and shaded sides part by colour as well as by brightness)
	env.ambient_light_color = Color(sky[0]).lerp(Color(sky[1]), 0.4).lerp(Color.WHITE, 0.5).lerp(SHADE_TINT, 0.3)
	env.ambient_light_energy = 0.58 if night else (0.62 if alien else 0.52)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR  # (filmic washes out the pixel art's bright colours)
	env.ssao_enabled = not OS.has_feature("web")  # contact shadows where blocks, trees and houses meet the ground
	env.ssao_radius = 0.45  # (wider darkens whole houses: they're only a unit tall)
	env.ssao_intensity = 1.1
	env.ssao_power = 1.3
	env.ssao_light_affect = 0.15  # (a little into the sunlit side too: the creases inked in, as the sheets')
	env.glow_enabled = true  # bloom on bright things: lamps, coins, sunlit sand and snow
	env.glow_intensity = 0.2 + float(look.glow) * 0.4
	env.glow_strength = 0.9
	env.glow_hdr_threshold = 1.6  # (only real light glows - lamps, coins, gems: sunlit leaves and sand went white
	# with it at 1.1 on PC, where the picture goes past full white; the browser's never does, so it never glowed there)
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE  # (soft light crushes dark colours to black)
	env.adjustment_enabled = true
	env.adjustment_saturation = float(look.saturation) + 0.05
	env.adjustment_contrast = float(look.contrast) + 0.1
	env.fog_enabled = true  # a touch of haze toward the horizon, lit by the sun
	env.fog_light_color = SkyBoxes.horizon(sky_id) if custom != null else Color(sky[1])  # (the haze matches the sky)
	env.fog_density = 0.0024  # (a bit more depth: far hills melt toward the sky)
	env.fog_aerial_perspective = 0.3  # (and take on the sky's own colours as they go, not one flat haze)
	env.fog_sky_affect = 0.0  # (the haze is for the land: on the sky - infinitely far - it was one flat colour)
	env.fog_sun_scatter = 0.25
	var edges := InkLines.edge_pass()  # (desktop: the full-screen ink lines - InkLines)
	if edges != null:
		return [we, sun, edges]
	return [we, sun]


## Which of the theme's decor sprites a flower / snowman / decor prop shows.
static func decor_pic(p: Dictionary) -> int:
	match str(p.get("type", "")):
		"flower": return 0
		"snowman": return 4
	return clampi(int(p.get("pic", 0)), 0, 5)


## How big a growing prop stands on an open island (a map with relief): trees several times your height, boulders of
## every size, each a little its own (by its cell). 1 on the small maps, as they were made.
const GROW_SIZE := {"tree": [2.3, 0.3], "pine": [2.5, 0.35], "palm": [2.2, 0.25], "bush": [1.4, 0.3], "rock": [1.6, 0.9],
	"cactus": [1.8, 0.35], "mushroom": [1.4, 0.5], "crystal": [1.7, 0.6]}


static func grow_scale(m: MapData, type: String, c: Vector2i) -> float:
	if not m.has_relief() or not GROW_SIZE.has(type):
		return 1.0
	var spec: Array = GROW_SIZE[type]
	var r := float(absi(hash(c)) % 1000) / 1000.0
	return float(spec[0]) * (1.0 + (r - 0.5) * 2.0 * float(spec[1]))


## A loose prop's model in `hold` (round its own bottom middle), as the fixed ones are built.
static func _loose_model(hold: Node3D, p: Dictionary, m: MapData, c: Vector2i, gs: float) -> void:
	match str(p.get("type", "")):
		"rock":
			_holder(hold, Vector3.ZERO, gs, c).add_child(TreeModels.instance("rock", m.theme, c))
		"bush":
			bush(_holder(hold, Vector3.ZERO, gs, c), Vector3.ZERO, m.theme, c)
		"cactus":
			cactus(_holder(hold, Vector3.ZERO, gs, c), Vector3.ZERO)
		"mushroom":
			mushroom(_holder(hold, Vector3.ZERO, gs, c), Vector3.ZERO, c)
		"crystal":
			crystal(_holder(hold, Vector3.ZERO, gs, c), Vector3.ZERO, c)
		"fence":
			fence(hold, Vector3.ZERO, bool(p.get("across", false)))
		"lamp":
			lamp(hold, Vector3.ZERO)
		"hay":
			hay(hold, Vector3.ZERO, c)
		"flower":
			hold.add_child(FlowerModels.instance(c))
		_:  # snowman, decor: the theme's scenery picture, standing up
			var sp := Sprite3D.new()
			sp.texture = Art.tile_texture(m.theme, "decor_%d" % decor_pic(p))
			sp.set_meta(&"tile", [m.theme, "decor_%d" % decor_pic(p)])
			sp.pixel_size = 0.02
			sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sp.position = Vector3(0, 0.6, 0)
			hold.add_child(sp)


## A node at `top`, `gs` times the size and turned its own way, for a prop to be built in (round its own origin).
static func _holder(parent: Node3D, top: Vector3, gs: float, c: Vector2i) -> Node3D:
	if is_equal_approx(gs, 1.0):
		var plain := Node3D.new()
		plain.position = top
		parent.add_child(plain)
		return plain
	var h := Node3D.new()
	h.position = top
	h.rotation.y = float(absi(hash(c * 3)) % 628) / 100.0
	h.scale = Vector3.ONE * gs
	parent.add_child(h)
	return h


## Each theme's spawn platform: its stone, the inlay, the posts round the rim (how many, how tall, how thick) and
## what tops them (a lantern, a flame, a crystal, a light...), and a little something at each post's foot.
const SPAWN_LOOK := {
	"meadow": {"base": Color(0.72, 0.7, 0.62), "inlay": Color(0.5, 0.74, 0.36), "post": Color(0.55, 0.38, 0.2), "tip": Color(1.0, 0.86, 0.3), "posts": 6, "h": 1.3, "w": 0.16, "foot": Color(0.95, 0.4, 0.55)},
	"snow": {"base": Color(0.78, 0.88, 0.96), "inlay": Color(0.55, 0.78, 0.95), "post": Color(0.66, 0.86, 0.98), "tip": Color(0.9, 0.98, 1.0), "posts": 6, "h": 1.6, "w": 0.22, "foot": Color(1, 1, 1)},
	"haunt": {"base": Color(0.32, 0.28, 0.38), "inlay": Color(0.5, 0.3, 0.62), "post": Color(0.18, 0.15, 0.2), "tip": Color(0.75, 0.5, 1.0), "posts": 6, "h": 1.5, "w": 0.14, "foot": Color(1.0, 0.55, 0.12)},
	"castle": {"base": Color(0.26, 0.22, 0.24), "inlay": Color(0.7, 0.2, 0.12), "post": Color(0.2, 0.18, 0.18), "tip": Color(1.0, 0.55, 0.1), "posts": 4, "h": 1.4, "w": 0.3, "foot": Color(0.4, 0.36, 0.36)},
	"west": {"base": Color(0.6, 0.42, 0.26), "inlay": Color(0.82, 0.62, 0.32), "post": Color(0.48, 0.3, 0.16), "tip": Color(0.7, 0.5, 0.3), "posts": 8, "h": 1.0, "w": 0.14, "foot": Color(0.85, 0.75, 0.45)},
	"pirate": {"base": Color(0.58, 0.4, 0.22), "inlay": Color(0.9, 0.8, 0.5), "post": Color(0.42, 0.28, 0.14), "tip": Color(0.95, 0.85, 0.35), "posts": 6, "h": 1.2, "w": 0.2, "foot": Color(0.5, 0.32, 0.16)},
	"desert": {"base": Color(0.88, 0.74, 0.5), "inlay": Color(0.3, 0.6, 0.75), "post": Color(0.84, 0.68, 0.44), "tip": Color(1.0, 0.85, 0.35), "posts": 4, "h": 1.8, "w": 0.32, "foot": Color(0.8, 0.62, 0.4)},
	"alien": {"base": Color(0.36, 0.38, 0.46), "inlay": Color(0.3, 0.95, 0.9), "post": Color(0.55, 0.58, 0.66), "tip": Color(0.4, 1.0, 0.85), "posts": 6, "h": 1.7, "w": 0.1, "foot": Color(0.8, 0.4, 1.0)},
}
const SPAWN_R := 2.7   # the platform's radius (it fits the Start's pad of 3 x 3 cells)


## An open island's spawn platform (the Start, where everyone begins and where fast travel lands): a low eight-sided
## dais in the theme's stone you step straight up onto, a gold star inlaid in its middle, and posts round its rim
## topped with the theme's lights. The posts are solid; the middle's open.
static func spawn_platform(parent: Node3D, solids: StaticBody3D, top: Vector3, theme: String) -> void:
	var look: Dictionary = SPAWN_LOOK.get(theme, SPAWN_LOOK["meadow"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base: Color = look.base
	var h := 0.28
	var sides := 8
	for i in sides:  # the dais: its top (a lighter inner ring, the inlay), its rim
		var a0 := TAU * (i + 0.5) / sides
		var a1 := TAU * (i + 1.5) / sides
		var o0 := Vector3(cos(a0), 0, sin(a0)) * SPAWN_R
		var o1 := Vector3(cos(a1), 0, sin(a1)) * SPAWN_R
		var i0 := o0 * 0.72
		var i1 := o1 * 0.72
		for tri in [[o0, o1, i1], [o0, i1, i0]]:
			for v: Vector3 in tri:
				st.set_color(base.lightened(0.06))
				st.set_normal(Vector3.UP)
				st.add_vertex(v + Vector3(0, h, 0))
		for tri in [[i0, i1, Vector3.ZERO]]:
			for v: Vector3 in tri:
				st.set_color(look.inlay if i % 2 == 0 else (look.inlay as Color).darkened(0.12))
				st.set_normal(Vector3.UP)
				st.add_vertex(v + Vector3(0, h + 0.01, 0))
		var nrm := ((o0 + o1) * 0.5).normalized()
		for v in [o0 + Vector3(0, h, 0), o1 + Vector3(0, h, 0), o1 + Vector3(0, -0.4, 0), o0 + Vector3(0, h, 0), o1 + Vector3(0, -0.4, 0), o0 + Vector3(0, -0.4, 0)]:
			st.set_color(base.darkened(0.25))
			st.set_normal(nrm)
			st.add_vertex(v)
	for i in 5:  # the star
		var a := TAU * i / 5.0 - PI * 0.5
		var tip := Vector3(cos(a), 0, sin(a)) * 1.1
		var l := Vector3(cos(a - 0.63), 0, sin(a - 0.63)) * 0.42
		var r := Vector3(cos(a + 0.63), 0, sin(a + 0.63)) * 0.42
		for v in [Vector3.ZERO, l, tip, Vector3.ZERO, tip, r]:
			st.set_color(Color(1.0, 0.84, 0.25))
			st.set_normal(Vector3.UP)
			st.add_vertex(v + Vector3(0, h + 0.02, 0))
	var n: int = look.posts
	var ph: float = look.h
	var pw: float = look.w
	for i in n:  # the posts, their lights, something at each foot
		var a := TAU * (i + (0.0 if n == 6 else 0.5)) / n  # (six: one each side, none at the crowd's corners)
		var at := Vector3(cos(a), 0, sin(a)) * (SPAWN_R - pw * 0.5)  # (on the rim's very edge: a full 24 stand inside them)
		cbox(st, at + Vector3(-pw, h, -pw), at + Vector3(pw, h + ph, pw), look.post)
		cbox(st, at + Vector3(-pw * 1.5, h + ph, -pw * 1.5), at + Vector3(pw * 1.5, h + ph + pw * 2.2, pw * 1.5), look.tip)
		var out := Vector3(cos(a), 0, sin(a)) * 0.34
		cbox(st, at + out * 0.0 + Vector3(-0.12, h, -0.12) - out, at - out + Vector3(0.12, h + 0.22, 0.12), look.foot)
		if solids != null:
			cylinder_collider(solids, top + at + Vector3(0, h + ph * 0.5, 0), pw + 0.02, ph)
	var mi := MeshInstance3D.new()
	mi.name = "SpawnPlatform"
	mi.mesh = st.commit()
	mi.material_override = vcolor_material()
	mi.position = top
	parent.add_child(mi)
	if solids != null:  # (the dais: a low step up)
		var a := SPAWN_R * cos(PI / 8.0)  # (its eight sides as three boxes: a cross and a square, the collision only does boxes)
		var b := a * tan(PI / 8.0)
		box_collider(solids, top + Vector3(0, h * 0.5, 0), Vector3(a * 2.0, h, b * 2.0))
		box_collider(solids, top + Vector3(0, h * 0.5, 0), Vector3(b * 2.0, h, a * 2.0))
		box_collider(solids, top + Vector3(0, h * 0.5, 0), Vector3(a * 1.414, h, a * 1.414))


## A warp pad (crouch on it to warp to its partner): the island's Start pad made small - its dais in the theme's
## stone, four posts with lit tips, and a glowing ring with a slow swirl in the middle (WARP_SHADER).
const WARP_R := 1.0


static func warp_pad(theme: String) -> Node3D:
	var look: Dictionary = SPAWN_LOOK.get(theme, SPAWN_LOOK["meadow"])
	var root := Node3D.new()
	root.name = "WarpPad"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base: Color = look.base
	var h := 0.14
	var sides := 8
	for i in sides:
		var a0 := TAU * (i + 0.5) / sides
		var a1 := TAU * (i + 1.5) / sides
		var o0 := Vector3(cos(a0), 0, sin(a0)) * WARP_R
		var o1 := Vector3(cos(a1), 0, sin(a1)) * WARP_R
		for tri in [[o0, o1, Vector3.ZERO]]:
			for v: Vector3 in tri:
				st.set_color(base.lightened(0.06) if i % 2 == 0 else base)
				st.set_normal(Vector3.UP)
				st.add_vertex(v + Vector3(0, h, 0))
		var nrm := ((o0 + o1) * 0.5).normalized()
		for v in [o0 + Vector3(0, h, 0), o1 + Vector3(0, h, 0), o1 + Vector3(0, -0.3, 0), o0 + Vector3(0, h, 0), o1 + Vector3(0, -0.3, 0), o0 + Vector3(0, -0.3, 0)]:
			st.set_color(base.darkened(0.25))
			st.set_normal(nrm)
			st.add_vertex(v)
	var pw := 0.07
	for i in 4:  # four short posts on the rim, their tips lit
		var a := TAU * (i + 0.5) / 4.0
		var at := Vector3(cos(a), 0, sin(a)) * (WARP_R - 0.1)
		cbox(st, at + Vector3(-pw, h, -pw), at + Vector3(pw, h + 0.5, pw), look.post)
		cbox(st, at + Vector3(-pw * 1.5, h + 0.5, -pw * 1.5), at + Vector3(pw * 1.5, h + 0.5 + pw * 2.2, pw * 1.5), look.tip)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = vcolor_material()
	root.add_child(mi)
	var glow := MeshInstance3D.new()  # the ring and its swirl, glowing (the theme's inlay colour, brightened)
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * WARP_R * 1.7
	glow.mesh = q
	glow.position = Vector3(0, h + 0.015, 0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	if _warp_shader == null:
		_warp_shader = Shader.new()
		_warp_shader.code = WARP_SHADER
	mat.shader = _warp_shader
	mat.set_shader_parameter(&"col", (look.inlay as Color).lightened(0.35))
	glow.material_override = mat
	root.add_child(glow)
	return root


static var _warp_shader: Shader

const WARP_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 col : source_color = vec4(0.5, 1.0, 0.95, 1.0);
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float pulse = 0.75 + 0.25 * sin(TIME * 3.0);
	float ring = smoothstep(0.08, 0.0, abs(r - 0.86)) * pulse;
	float inner = smoothstep(0.05, 0.0, abs(r - 0.55)) * 0.6;
	float arms = pow(0.5 + 0.5 * sin(a * 3.0 - r * 7.0 + TIME * 2.2), 6.0) * smoothstep(0.9, 0.2, r) * 0.8;
	float core = smoothstep(0.35, 0.0, r) * 0.5 * pulse;
	float k = clamp(ring + inner + arms + core, 0.0, 1.0) * step(r, 1.0);
	ALBEDO = mix(col.rgb, vec3(1.0), clamp(ring * 0.5 + core, 0.0, 1.0));
	ALPHA = k;
}
"""


## A bridge's far end: two posts and a beam across the way on (`across`: the bridge's width), a lantern either side, the
## sign hanging from the beam. Grey while it's locked.
static func crossing(parent: Node3D, top: Vector3, across: Vector3, open: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Color(0.5, 0.32, 0.17) if open else Color(0.42, 0.42, 0.46)
	var dark := wood.darkened(0.3)
	for side in [-1.0, 1.0]:
		cbox(st, Vector3(side * 2.2 - 0.22, 0, -0.22), Vector3(side * 2.2 + 0.22, 3.4, 0.22), wood)
		cbox(st, Vector3(side * 2.2 - 0.3, 0, -0.3), Vector3(side * 2.2 + 0.3, 0.4, 0.3), dark)
		cbox(st, Vector3(side * 2.2 - 0.14, 3.4, -0.14), Vector3(side * 2.2 + 0.14, 3.75, 0.14), Color(1.0, 0.85, 0.35) if open else dark)
	cbox(st, Vector3(-2.7, 3.15, -0.26), Vector3(2.7, 3.55, 0.26), dark)
	cbox(st, Vector3(-1.4, 2.25, -0.06), Vector3(1.4, 3.05, 0.06), wood.lightened(0.25))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = vcolor_material()
	mi.position = top
	mi.rotation.y = 0.0 if across.x != 0.0 else PI * 0.5  # (built across x: turned when the bridge runs east-west)
	parent.add_child(mi)


## A long plank bridge over the open sea from a to b (scenery: the span between two islands' bridges), on posts
## every few units, rails along both sides.
static func bridge_span(a: Vector3, b: Vector3) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var length := flat.length()
	var dir := flat.normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var deck := Color(0.55, 0.36, 0.19)
	var y := maxf(a.y, 0.0)
	var n := maxi(1, ceili(length / 1.2))
	for i in n:  # planks across, each its own shade
		var t0 := float(i) / n
		var t1 := (float(i) + 0.85) / n
		var p0 := a + flat * t0
		var p1 := a + flat * t1
		var c := deck.darkened(0.12 * float((i * 7) % 3))
		var q := [p0 - side * 2.6, p1 - side * 2.6, p1 + side * 2.6, p0 + side * 2.6]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(c)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(q[k].x, y + 0.12, q[k].z))
	var posts := maxi(1, int(length / 6.0))
	for i in posts + 1:
		var at := a + flat * (float(i) / posts)
		for s in [-1.0, 1.0]:
			var pp: Vector3 = at + side * 2.5 * s
			cbox(st, Vector3(pp.x - 0.18, y - 3.0, pp.z - 0.18), Vector3(pp.x + 0.18, y + 1.1, pp.z + 0.18), deck.darkened(0.35))
	for s in [-1.0, 1.0]:  # the rails
		var r0: Vector3 = a + side * 2.5 * s
		var r1: Vector3 = b + side * 2.5 * s
		var up := Vector3(0, y + 0.95, 0)
		var w := side * 0.08
		var q := [r0 - w, r1 - w, r1 + w, r0 + w]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(deck.lightened(0.1))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(q[k].x, up.y, q[k].z))
	var mi := MeshInstance3D.new()
	mi.name = "BridgeSpan"
	mi.mesh = st.commit()
	mi.material_override = vcolor_material()
	return mi


## A far island: its land every `stride` cells as a low, smooth shape in its grounds' colours (MapScreen's), down
## to the sea round its edge, and its tallest woods as a few dark lumps. For the horizon (WorldMap._build_horizon).
## The far islands' heights as silhouette() reads them, worked out ahead (tools/far_heights.gd, run by each export):
## smoothing a whole island's ground just to see it on the horizon was half a second of an island's first load.
## Each has its island's key: one changed since is worked out here as before.
const FAR_FILE := "res://assets/gen/far_heights.json"
static var _far: Dictionary = {}
static var _far_read := false


static func far_key(m: MapData) -> int:
	return hash([m.width, m.depth, m.heights, m.relief, m.ground, m.nodes, m.extra])


static func _far_heights(m: MapData, stride: int) -> PackedFloat32Array:
	if not _far_read:
		_far_read = true
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FAR_FILE)) if FileAccess.file_exists(FAR_FILE) else null
		if d is Dictionary:
			_far = d
	var e: Variant = _far.get(m.path)
	if stride != 3 or not e is Dictionary or str(e.get("key", "")) != str(far_key(m)):
		return PackedFloat32Array()
	var raw := Marshalls.base64_to_raw(str(e.hs)).decompress(int(e.size), FileAccess.COMPRESSION_DEFLATE)
	return raw.to_float32_array()


## A cell's height in a far island's picture (the sea: a little under the water).
static func far_height(m: MapData, c: Vector2i) -> float:
	var g := m.ground_at(c.x, c.y)
	return m.surface_y(Vector3((c.x + 0.5) * CELL, 0, (c.y + 0.5) * CELL)) if g != "." and g != MapData.POOL else -1.2


static func silhouette(m: MapData, stride := 3) -> MeshInstance3D:
	var w := m.width / stride + 1
	var d := m.depth / stride + 1
	var hs := PackedFloat32Array()
	var cs: Array[Color] = []
	var land := PackedByteArray()
	var known := _far_heights(m, stride)
	hs.resize(w * d)
	land.resize(w * d)
	for gz in d:
		for gx in w:
			var c := Vector2i(mini(gx * stride, m.width - 1), mini(gz * stride, m.depth - 1))
			var g := m.ground_at(c.x, c.y)
			var on := g != "." and g != MapData.POOL
			land[gz * w + gx] = 1 if on else 0
			hs[gz * w + gx] = known[gz * w + gx] if known.size() == w * d else far_height(m, c)
			var col: Color = MapScreen.GROUND_COL.get(g, Color(0.4, 0.6, 0.4)) if on else Color(0.3, 0.5, 0.7)
			if on and TerrainTools._slope(m, c.x, c.y) > 2.6:
				col = MapScreen.GROUND_COL["r"]
			cs.append(col)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for gz in d - 1:
		for gx in w - 1:
			var ids := [gz * w + gx, gz * w + gx + 1, (gz + 1) * w + gx + 1, (gz + 1) * w + gx]
			if land[ids[0]] + land[ids[1]] + land[ids[2]] + land[ids[3]] == 0:
				continue
			any = true
			var pts: Array[Vector3] = []
			for k in 4:
				var gxx := gx + (1 if k == 1 or k == 2 else 0)
				var gzz := gz + (1 if k >= 2 else 0)
				pts.append(Vector3(gxx * stride * CELL, hs[ids[k]], gzz * stride * CELL))
			var nrm := (pts[3] - pts[0]).cross(pts[1] - pts[0]).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(cs[ids[k]])
				st.set_normal(nrm)
				st.add_vertex(pts[k])
	if not any:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "FarIsland"
	mi.mesh = st.commit()
	mi.material_override = vcolor_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## How big a place (a level's display, a house, a pipe, the Start) stands on an open island (a map with relief);
## 1 on the small maps. WorldMap._node_under reaches that much further for it too.
const NODE_SIZE := {"level": 2.0, "house": 2.6, "minigame": 2.6, "pipe": 1.7, "start": 1.6}


## Occlusion culling (desktop; Godot's occlusion raster isn't in web builds): a coarse copy of the island's ground,
## kept just under the real surface everywhere, so trees, props and figures behind a hill or a cliff aren't drawn.
## One vertex every OCC_STEP cells, each as low as the lowest ground round it: it can only ever hide what the
## ground itself hides.
const OCC_STEP := 2
const OCC_SINK := 0.4  # (world units under the lowest ground near each vertex)


static func ground_occluder(m: MapData) -> OccluderInstance3D:
	if OS.has_feature("web") or not ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling", false) 			or m.width < 4 or m.depth < 4:
		return null
	var sea_floor := m.sea_y() - 8.0  # (once: sea_y reads the whole map)
	var low := PackedFloat32Array()  # (each cell's lowest point)
	low.resize(m.width * m.depth)
	for z in m.depth:
		for x in m.width:
			var h := m.level_at(x, z)
			if m.has_land(x, z):
				var k := m.corners(x, z)
				h = minf(minf(k[0], k[1]), minf(k[2], k[3]))
			low[z * m.width + x] = h * MapData.STEP
			if not m.has_land(x, z) or m.is_pool(x, z):  # (water: under its floor, so swimmers - hats and all - never get culled)
				low[z * m.width + x] = minf(h * MapData.STEP - 8.0, sea_floor)
	var nx := m.width / OCC_STEP + 1
	var nz := m.depth / OCC_STEP + 1
	var verts := PackedVector3Array()
	verts.resize(nx * nz)
	for j in nz:
		for i in nx:
			var cx := i * OCC_STEP
			var cz := j * OCC_STEP
			var y := INF
			for z in range(maxi(cz - OCC_STEP, 0), mini(cz + OCC_STEP, m.depth)):
				for x in range(maxi(cx - OCC_STEP, 0), mini(cx + OCC_STEP, m.width)):
					y = minf(y, low[z * m.width + x])
			verts[j * nx + i] = Vector3(mini(cx, m.width) * MapData.CELL, y - OCC_SINK, mini(cz, m.depth) * MapData.CELL)
	var idx := PackedInt32Array()
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			idx.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
	var shape := ArrayOccluder3D.new()
	shape.set_arrays(verts, idx)
	var oi := OccluderInstance3D.new()
	oi.name = "GroundOccluder"
	oi.occluder = shape
	return oi


## A place is built (everything on `parent` from child `from` on): greyed all over if it isn't open yet (LockedLook), and
## kept with its name for the scene that opens it.
static func _place_done(out: Dictionary, parent: Node3D, from: int, n: Dictionary, open: bool) -> void:
	var parts: Array[Node3D] = []
	var sign_: Label3D = null
	for i in range(from, parent.get_child_count()):
		var c := parent.get_child(i)
		if c is Label3D:
			sign_ = c
		elif c is Node3D and not c is Sprite3D:
			parts.append(c)
	if not open:
		for part in parts:
			LockedLook.cover(part)
	if sign_ != null and not open:
		sign_.modulate = Color(0.66, 0.67, 0.74)
	out.places[str(n.get("id", ""))] = {"parts": parts, "label": sign_}


## The padlock on a locked level's door, over its boards.
static func hang_padlock(way_in: Node3D, boss: bool) -> Node3D:
	var lock := LockedLook.padlock()
	lock.position = EntranceModels.lock_spot(boss)
	way_in.add_child(lock)
	return lock


## The ground and the water are never culled by the ground's own occluder: Godot tests it on a coarse picture (a pixel
## of it is some 16 of the screen's), and a patch of far ground showing over a hill's edge was taken for hidden - the
## pale sky flashed through it for a moment as the camera moved. What stands on the ground is still culled.
static func always_drawn(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).ignore_occlusion_culling = true
	for c in n.get_children():
		always_drawn(c)


static func node_scale(m: MapData, type: String) -> float:
	return float(NODE_SIZE.get(type, 1.0)) if m.has_relief() else 1.0


## Where to stand at place `n` (its feet): out in front of a house's door or a stall's counter, never in its walls -
## everywhere someone's put down by it (fast travel, back from a minigame, after a wipe) goes by this. Any other place:
## its middle.
static func stand_spot(m: MapData, n: Dictionary) -> Vector3:
	var top := m.cell_top(m.node_cell(n))
	var type := str(n.get("type", ""))
	if type != "house" and type != "minigame":
		return top
	var ns := node_scale(m, "house")
	if type == "house" and str(n.get("kind", "items")) == "shop":
		var sk := ns * STALL_SCALE
		var out: float = float(STALL_SOLIDS[0][1].z) * sk + 0.55
		return top + _quarter(Vector3(0, 0, out), stall_facing(m, m.node_cell(n), sk))
	if type == "house" or type == "minigame":
		var front := 0.0
		for s: Array in PlaceModels.solids(PlaceModels.kind_of(n), PlaceModels.look_at(m, n)):
			front = maxf(front, float(s[2].z) if str(s[0]) == "box" else (float(s[1].y) if str(s[0]) == "gable" else float(s[1])))
		return top + _quarter(Vector3(0, 0, front * ns + 0.65), stall_facing(m, m.node_cell(n), ns))
	return top


static func pipe_label(n: Dictionary) -> String:
	var to := str(n.get("to", ""))
	var dm := MapData.load_file(to) if Content.exists(to) else null
	return "To " + (dm.name if dm != null else "?")


## Fresh copies of 3D ? block and used block textures (cubemaps).
static func block_textures(_theme: String) -> Array:
	var out := []
	for path in ["res://assets/gen/metal_block_3d.png", "res://assets/gen/metal_used_3d.png"]:  # (tools/make_metal_blocks.py)
		var img: Image = load(path).get_image()
		if not img.has_mipmaps():
			img.generate_mipmaps()  # (drawn smooth: sampled smooth, far off too)
		out.append(ImageTexture.create_from_image(img))
	return out


## A map ? box's underside above the ground under it (MapPlayer: head 1.35 up, a jump's feet ~3.6).
const BLOCK_GAP := 2.4


static func box_collider(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	if body == null:
		return
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = center
	body.add_child(cs)


## A box from `lo` to `hi` with a sloped top: `k`, its four top corners' heights (north-west, north-east, south-east,
## south-west: MapCollide._surface; a fifth number, 1: split the other way). For roofs. On "fixed" bodies only.
static func slope_collider(body: StaticBody3D, lo: Vector3, hi: Vector3, k: PackedFloat32Array) -> void:
	if body == null:
		return
	var cs := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()  # (for the rays, the balls and the rest that go by physics)
	hull.points = PackedVector3Array([lo, Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z),
		Vector3(lo.x, k[0], lo.z), Vector3(hi.x, k[1], lo.z), Vector3(hi.x, k[2], hi.z), Vector3(lo.x, k[3], hi.z)])
	cs.shape = hull
	cs.set_meta(&"slope", [lo, hi, k])
	body.add_child(cs)


## A pitched roof's two slopes, its ridge over `at`, `half` its half length along the ridge (x) and half depth across it
## (y), from the eaves at height `y0` up to the ridge at `y1` (over `at`). `turns`: quarter turns. `thick`: a thin roof
## open underneath (0: solid down to its eaves), in strips, each no lower inside than the roof's own underside.
static func gable_collider(body: StaticBody3D, at: Vector3, half: Vector2, y0: float, y1: float, turns := 0, thick := 0.0) -> void:
	var strips := 1 if thick <= 0.0 else 4
	for side: float in [-1.0, 1.0]:
		for i in strips:
			var za := half.y * i / strips
			var zb := half.y * (i + 1) / strips
			var ya := at.y + lerpf(y1, y0, float(i) / strips)
			var yb := at.y + lerpf(y1, y0, float(i + 1) / strips)
			var a := _quarter(Vector3(-half.x, 0, za * side), turns)
			var b := _quarter(Vector3(half.x, 0, zb * side), turns)
			var lo := at + Vector3(minf(a.x, b.x), 0, minf(a.z, b.z))
			var hi := at + Vector3(maxf(a.x, b.x), 0, maxf(a.z, b.z))
			lo.y = yb - (thick if thick > 0.0 else 0.06)
			hi.y = ya
			var out := _quarter(Vector3(0, 0, side), turns)  # (the way this slope goes down)
			var k := PackedFloat32Array([yb, yb, yb, yb])
			for q in 4:
				var x := -1.0 if q == 0 or q == 3 else 1.0
				var z := -1.0 if q < 2 else 1.0
				if x * out.x + z * out.z < 0.0:
					k[q] = ya
			slope_collider(body, lo, hi, k)


## A four-sided spire (or a cap's dome, near enough): `half` wide each way, from `y0` at its edge up to `y1` in its middle.
static func spire_collider(body: StaticBody3D, at: Vector3, half: float, y0: float, y1: float) -> void:
	for q in 4:  # (north-west, north-east, south-east, south-west quarters: the middle is each one's far corner)
		var x := -half if q == 0 or q == 3 else 0.0
		var z := -half if q < 2 else 0.0
		var k := PackedFloat32Array([at.y + y0, at.y + y0, at.y + y0, at.y + y0, float(q % 2)])
		k[(q + 2) % 4] = at.y + y1
		slope_collider(body, at + Vector3(x, y0 - 0.06, z), at + Vector3(x + half, y1, z + half), k)


static func cylinder_collider(body: StaticBody3D, center: Vector3, radius: float, height: float) -> void:
	if body == null:
		return
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	cs.shape = c
	cs.position = center
	body.add_child(cs)


const SIGN_TALL := 0.0105  # a sign's letters: world units a point of its size


static func label(parent: Node3D, at: Vector3, text: String, size: int) -> Label3D:
	var l := Label3D.new()
	l.font = LuckyArt.font()  # (smooth and bold: drawn large and shown small, so it's sharp up close too)
	l.text = text
	l.font_size = 72
	l.outline_size = 22
	l.pixel_size = SIGN_TALL * size / 72.0
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color(1, 0.95, 0.75)
	l.outline_modulate = Color(0.1, 0.08, 0.05)
	l.position = at
	parent.add_child(l)
	return l


static func tree(parent: Node3D, at: Vector3, c: Vector2i, theme: String) -> void:
	var mi := TreeModels.instance("tree", theme, c)
	mi.position = at
	parent.add_child(mi)


static func pine(parent: Node3D, at: Vector3, c := Vector2i.ZERO, theme := "") -> void:
	var mi := TreeModels.instance("pine", theme, c)
	mi.position = at
	parent.add_child(mi)


## An island crown's look, now (and again whenever the Items style or the 3D models switch: WorldMap._props_models):
## its 3D model turning in place of the picture, or the picture.
static func crown_look(sprite: Sprite3D, hat: int, models: bool) -> void:
	var model: Node = sprite.get_node_or_null("CrownModel")
	if models and model == null:
		var m := crown_model(hat)
		if m != null:
			m.name = "CrownModel"
			sprite.add_child(m)
			sprite.texture = null
	elif not models:
		if model != null:
			model.queue_free()
		sprite.texture = Hats.texture(hat)


## Every plain-coloured mesh under `root` (the trees, rocks, fences... that never move) into one mesh: each
## part's colour goes into its vertices, so one material draws them all. Parts that glow, have a texture or are
## see-through stay as they are, and so does anything that isn't a mesh (labels, sprites). Presentation only.
## The merged trees, rocks and props' material: vertex coloured, rough, and thinned by a fine dither wherever it
## stands between this machine's camera and one of the players it's following (a tube along each line of sight),
## so a tree or a rock never hides them. Only from the camera that follows each (splitscreen: each window's own):
## shadows and the lenses draw it whole.
## WorldMap.see_players() feeds it each frame. Presentation only.
const SEE_MOST := 8
static var _see: ShaderMaterial

static func see_through() -> ShaderMaterial:
	if _see == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_back, diffuse_toon, specular_disabled;
uniform vec3 eyes[8];  // (whose camera looks at each target)
uniform vec3 targets[8];
uniform int count = 0;
uniform float radius = 1.7;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = COLOR.rgb;
#else
	ALBEDO = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));  // (sRGB as drawn: VCOL_SRGB)
#endif
	ROUGHNESS = 0.55;  // (toon: one soft cel step, as TreeModels.material)
	if (count > 0) {
		float keep = 1.0;
		for (int i = 0; i < 8; i++) {
			if (i >= count) break;
			vec3 eye = eyes[i];
			if (distance(CAMERA_POSITION_WORLD, eye) > 1.0) continue;
			vec3 seg = targets[i] - eye;
			float len2 = max(dot(seg, seg), 0.0001);
			float t = clamp(dot(world - eye, seg) / len2, 0.0, 1.0);
			if (t > 0.04 && t < 0.97) {
				float d = distance(world, eye + seg * t);
				float r = radius * mix(0.55, 1.0, t);  // (a cone: narrower near the camera)
				keep = min(keep, smoothstep(r * 0.55, r, d));
			}
		}
		// a 4x4 ordered dither: the further inside the tube, the more of it goes
		ivec2 px = ivec2(FRAGCOORD.xy) % 4;
		int bayer[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
		float limit = (float(bayer[px.y * 4 + px.x]) + 0.5) / 16.0;
		if (keep < 1.0 && keep * 0.8 + 0.1 < limit) {
			discard;
		}
	}
}
"""
		_see = ShaderMaterial.new()
		_see.shader = sh
	_see.next_pass = InkLines.see_hull()  # (their ink line, thinned with them: InkLines)
	return _see


## Who this machine's cameras follow (their middles) and where the camera on each is, for see_through().
static func see_from(eyes: PackedVector3Array, who: PackedVector3Array) -> void:
	if _see == null:
		return
	var n := mini(who.size(), SEE_MOST)
	eyes.resize(SEE_MOST)
	who.resize(SEE_MOST)
	_see.set_shader_parameter(&"eyes", eyes)
	_see.set_shader_parameter(&"targets", who)
	_see.set_shader_parameter(&"count", n)
	InkLines.see_from(eyes, who, n)


## Merged by region (MERGE_REGION metres a side, each prop by its middle): one draw per region, not per prop, and
## still culled - the camera and each shadow split draw only the regions they see, not the whole island's props.
const MERGE_REGION := 24.0


## One surface of `mesh` added to a merge's arrays (`into`: [verts, normals, colours, indices]), `t` taking it into the
## merge's space, coloured as `mat` draws it (TreeModels: per vertex; no `mat`, no colours: BossModel's tint is a uniform). The sums are on whole arrays - the engine's - but
## for the indices' offset (and the rare prop scaled unevenly, its normals evened one by one): an island merges ~1M.
static func bake_surface(into: Array, mesh: Mesh, surf: int, t: Transform3D, mat: StandardMaterial3D) -> void:
	var arr := _arrays_of(mesh, surf)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var verts: PackedVector3Array = into[0]
	var norms: PackedVector3Array = into[1]
	var cols: PackedColorArray = into[2]
	var idx: PackedInt32Array = into[3]
	into.fill(null)  # (so the appends below don't copy the arrays: they're only held here till put back)
	var base := verts.size()
	verts.append_array(t * v)
	var nn: Variant = arr[Mesh.ARRAY_NORMAL]
	var s := t.basis.get_scale()
	if nn == null or (nn as PackedVector3Array).size() != v.size():
		var up := PackedVector3Array()
		up.resize(v.size())
		up.fill(Vector3.UP)
		norms.append_array(up)
	elif absf(s.x - s.y) < 1e-4 and absf(s.y - s.z) < 1e-4:  # (scaled evenly: turned, and still unit length)
		norms.append_array(Transform3D(t.basis.orthonormalized(), Vector3.ZERO) * (nn as PackedVector3Array))
	else:  # (their lengths don't matter: a mesh keeps only which way they point)
		norms.append_array(Transform3D(t.basis.inverse().transposed(), Vector3.ZERO) * (nn as PackedVector3Array))
	var vc: Variant = arr[Mesh.ARRAY_COLOR] if mat != null and mat.vertex_color_use_as_albedo else null
	if mat == null:
		pass
	elif vc != null and (vc as PackedColorArray).size() == v.size():
		if mat.albedo_color == Color.WHITE:
			cols.append_array(vc)
		else:
			for c: Color in (vc as PackedColorArray):
				cols.append(c * mat.albedo_color)
	else:
		var flat := PackedColorArray()
		flat.resize(v.size())
		flat.fill(mat.albedo_color)
		cols.append_array(flat)
	var ii: Variant = arr[Mesh.ARRAY_INDEX]
	var from := idx.size()
	if ii != null and (ii as PackedInt32Array).size() > 0:
		idx.append_array(ii)
		for k in range(from, idx.size()):
			idx[k] += base
	else:
		idx.append_array(_in_order(base, v.size()))
	into[0] = verts  # (packed arrays are values: put back)
	into[1] = norms
	into[2] = cols
	into[3] = idx


static var _order := PackedInt32Array()


## `n` numbers in order from `from`: a mesh's corners that aren't shared, as its triangles. (Copied from one list, not counted out.)
static func _in_order(from: int, n: int) -> PackedInt32Array:
	if _order.size() < from + n:
		_order = PackedInt32Array(range(maxi(from + n, _order.size() * 2)))
	return _order.slice(from, from + n)


## Merged props already made this session, by what they were made from (merge_static's sig): coming back to an
## island, its props are the same meshes in the same places - their merge too.
static var _merged := {}
static var _mesh_keys := {}  # a mesh's instance id -> its content's hash (props' meshes never change once made)


static var _decoded := {}  # while a merge is made: [mesh's instance id, surface] -> its arrays
static var _decoding := false


## A surface's arrays: unpacked once a merge, though it's asked for twice (what the merge is made of, then making it).
static func _arrays_of(mesh: Mesh, surf: int) -> Array:
	if not _decoding:
		return _read_arrays(mesh, surf)
	var id := Vector2i(mesh.get_instance_id() & 0x7fffffff, surf)
	var known: Variant = _decoded.get(id)
	if known != null and known[0] == mesh:
		return known[1]
	var arr := _read_arrays(mesh, surf)
	_decoded[id] = [mesh, arr]
	return arr


## A one-surface mesh that remembers its arrays, to be joined into another from them (_read_arrays).
static func keep_arrays(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if arrays[Mesh.ARRAY_VERTEX] != null and not (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.set_meta(&"arrays", arrays)
	return mesh


## (Asked of the mesh itself, a browser fetches them back from the graphics card, and waits for it each time: so from what
## it remembers - keep_arrays - or, a plain shape's, worked out again.)
static func _read_arrays(mesh: Mesh, surf: int) -> Array:
	if mesh.has_meta(&"arrays"):
		return mesh.get_meta(&"arrays")
	if not mesh is PrimitiveMesh:
		return mesh.surface_get_arrays(surf)
	var arr := (mesh as PrimitiveMesh).get_mesh_arrays()
	if mesh.has_meta(&"shared"):  # (_shape's: never changed)
		mesh.set_meta(&"arrays", arr)
	return arr


static func decoding(on: bool) -> void:
	_decoding = on
	_decoded.clear()


## What a mesh holds, as a number: the same shape made afresh (a fence's box, a world tree's crown) gives the same.
static func _content_key(mesh: Mesh) -> int:
	var id := mesh.get_instance_id()
	if _mesh_keys.has(id):
		return _mesh_keys[id]
	var all: Array = [mesh.get_class()]
	for s in mesh.get_surface_count():
		all.append(_arrays_of(mesh, s))
	var h := hash(all)
	if _mesh_keys.size() > 20000:
		_mesh_keys.clear()
	_mesh_keys[id] = h
	return h


static func merge_static(root: Node3D) -> void:
	var parts := {}  # region -> [verts, norms, cols, idx]
	var done: Array[MeshInstance3D] = []
	var todo: Array = []  # [the part, its transform into root's space, its material, its region]
	var sig: Array = []   # (what the merge is made from: the same as on an earlier visit, its meshes again - _merged)
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := mi.material_override as StandardMaterial3D
		if mi.mesh == null or mat == null or mat.albedo_texture != null or mat.emission_enabled \
				or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mi.get_child_count() > 0:
			continue
		var t := mi.transform  # (into root's space, up through its parents)
		var up := mi.get_parent()
		while up != root and up is Node3D:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		var mid := t * mi.mesh.get_aabb().get_center()
		var region := Vector2i(floori(mid.x / MERGE_REGION), floori(mid.z / MERGE_REGION))
		todo.append([mi, t, mat, region])
		sig.append([_content_key(mi.mesh), mat.albedo_color, mat.vertex_color_use_as_albedo, t])
		done.append(mi)
	if done.size() < 2:
		return
	var key := hash(sig)
	var made: Dictionary = _merged.get(key, {})  # region -> its mesh
	HitchLog.mark("    merge: %d parts, %s" % [done.size(), "reused" if not made.is_empty() else "built"])
	if made.is_empty():
		for job: Array in todo:
			var mi: MeshInstance3D = job[0]
			if not parts.has(job[3]):
				parts[job[3]] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
			for surf in mi.mesh.get_surface_count():
				bake_surface(parts[job[3]], mi.mesh, surf, job[1], job[2])
		for region: Vector2i in parts:
			var part: Array = parts[region]
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = part[0]
			arrays[Mesh.ARRAY_NORMAL] = part[1]
			arrays[Mesh.ARRAY_COLOR] = part[2]
			if part[3] != _in_order(0, (part[0] as PackedVector3Array).size()):  # (no corner shared: no list needed)
				arrays[Mesh.ARRAY_INDEX] = part[3]
			var built := ArrayMesh.new()
			built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			made[region] = built
		if _merged.size() >= 8:
			_merged.clear()
		_merged[key] = made
	for mi in done:
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	var m := see_through()
	var regions := made.keys()
	regions.sort()
	for region: Vector2i in regions:
		var mesh: ArrayMesh = made[region]
		var merged := MeshInstance3D.new()
		merged.name = "MergedStatics_%d_%d" % [region.x, region.y]
		merged.mesh = mesh
		merged.material_override = m
		merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(merged)


## A whole-island mesh cut into MERGE_REGION squares (each triangle by its middle), one MeshInstance3D a region
## under the Node3D returned, so the camera and each shadow split draw only the regions they see. Every vertex is
## copied as it was - position, normal, colour, UVs - so the regions meet with no crack or seam. Each surface keeps
## its material; `mi` (freed) gives its override, shadow setting and layers. A mesh with other vertex data: whole.
static func split_regions(mi: MeshInstance3D) -> Node3D:
	var root := Node3D.new()
	root.transform = mi.transform
	var mesh := mi.mesh
	if mesh == null:
		mi.free()
		return root
	var cuts := {}  # region -> {surface -> [arrays, old index -> new]}
	var sources := []
	for surf in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(surf)
		sources.append(arr)
		var plain := true
		for kind in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			plain = plain and arr[kind] == null
		if not plain or mesh.surface_get_primitive_type(surf) != Mesh.PRIMITIVE_TRIANGLES:
			mi.mesh = null
			var keep := mi.duplicate() as MeshInstance3D
			keep.mesh = mesh
			root.add_child(keep)
			mi.free()
			return root
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var tris := idx.size() if idx.size() > 0 else v.size()
		for t in range(0, tris - 2, 3):
			var i0 := idx[t] if idx.size() > 0 else t
			var i1 := idx[t + 1] if idx.size() > 0 else t + 1
			var i2 := idx[t + 2] if idx.size() > 0 else t + 2
			var mid := (v[i0] + v[i1] + v[i2]) / 3.0
			var region := Vector2i(floori(mid.x / MERGE_REGION), floori(mid.z / MERGE_REGION))
			if not cuts.has(region):
				cuts[region] = {}
			var by_surf: Dictionary = cuts[region]
			if not by_surf.has(surf):
				by_surf[surf] = [[], {}, PackedInt32Array()]  # [the old vertices kept, old -> new, the new indices]
			var cut: Array = by_surf[surf]
			var remap: Dictionary = cut[1]
			var kept: Array = cut[0]
			var new_idx: PackedInt32Array = cut[2]
			cut[2] = null  # (so the appends don't copy it)
			for old in [i0, i1, i2]:
				if not remap.has(old):
					remap[old] = kept.size()
					kept.append(old)
				new_idx.append(int(remap[old]))
			cut[2] = new_idx
	var regions := cuts.keys()
	regions.sort()
	for region: Vector2i in regions:
		var by_surf: Dictionary = cuts[region]
		var part := ArrayMesh.new()
		var surfs := by_surf.keys()
		surfs.sort()
		for surf: int in surfs:
			var src: Array = sources[surf]
			var kept: Array = by_surf[surf][0]
			var out := []
			out.resize(Mesh.ARRAY_MAX)
			out[Mesh.ARRAY_INDEX] = by_surf[surf][2]
			var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
			var dv := PackedVector3Array()
			dv.resize(kept.size())
			for k in kept.size():
				dv[k] = sv[kept[k]]
			out[Mesh.ARRAY_VERTEX] = dv
			if src[Mesh.ARRAY_NORMAL] != null:
				var sn: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
				var dn := PackedVector3Array()
				dn.resize(kept.size())
				for k in kept.size():
					dn[k] = sn[kept[k]]
				out[Mesh.ARRAY_NORMAL] = dn
			if src[Mesh.ARRAY_TANGENT] != null:
				var stg: PackedFloat32Array = src[Mesh.ARRAY_TANGENT]
				var dtg := PackedFloat32Array()
				dtg.resize(kept.size() * 4)
				for k in kept.size():
					for c in 4:
						dtg[k * 4 + c] = stg[int(kept[k]) * 4 + c]
				out[Mesh.ARRAY_TANGENT] = dtg
			if src[Mesh.ARRAY_COLOR] != null:
				var sc: PackedColorArray = src[Mesh.ARRAY_COLOR]
				var dc := PackedColorArray()
				dc.resize(kept.size())
				for k in kept.size():
					dc[k] = sc[kept[k]]
				out[Mesh.ARRAY_COLOR] = dc
			for uv_kind in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
				if src[uv_kind] != null:
					var su: PackedVector2Array = src[uv_kind]
					var du := PackedVector2Array()
					du.resize(kept.size())
					for k in kept.size():
						du[k] = su[kept[k]]
					out[uv_kind] = du
			part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
			part.surface_set_material(part.get_surface_count() - 1, mesh.surface_get_material(surf))
		var r := MeshInstance3D.new()
		r.name = "R_%d_%d" % [region.x, region.y]
		r.mesh = part
		r.material_override = mi.material_override
		r.cast_shadow = mi.cast_shadow
		r.layers = mi.layers
		root.add_child(r)
	mi.free()
	return root


## A ring portal standing on the ground (a 3D section's way in and out, as the levels' 2D ones): a dark
## frame round a turning swirl of colour, in the 2D ring's own colours. Faces `angle` (its swirl's +z).
## Returns its root (WorldMap reads PORTAL_MIDDLE off it for the spin-in).
const PORTAL_H := 2.7       # its height (the 2D ring's 112 px, to a map player's ~1.6 m)
const PORTAL_W := 1.75
static var _swirl_shader: Shader

## Each world's portals in its own colour (the swirl's hue; the 2D ring too: Portal3D).
const PORTAL_HUES := {"meadow": 0.27, "snow": 0.54, "haunt": 0.07, "castle": 0.0, "west": 0.11, "pirate": 0.46,
	"desert": 0.14, "alien": 0.86, "cave": 0.62, "manor": 0.76}


static func portal_hue(theme: String) -> float:
	return float(PORTAL_HUES.get(theme, 0.72))


## The ring's rim and glow in `theme`'s colour.
static func portal_colour(theme: String) -> Color:
	return Color.from_hsv(fmod(portal_hue(theme) + 0.02, 1.0), 0.45, 1.0)


static func portal(parent: Node3D, at: Vector3, angle: float, theme := "") -> Node3D:
	var tint := portal_colour(theme)
	var root := Node3D.new()
	root.name = "Portal"
	root.position = at
	root.rotation.y = angle
	parent.add_child(root)
	var mid := Vector3(0, PORTAL_H * 0.5 + 0.05, 0)
	var squash := Vector3(1.0, PORTAL_H / PORTAL_W, 1.0)  # (a ring, stretched up into the 2D one's oval)
	for ring: Array in [[0.92, 1.0, Color(0.05, 0.02, 0.1), false], [0.86, 0.92, tint, true]]:
		var tm := TorusMesh.new()
		tm.inner_radius = PORTAL_W * 0.5 * float(ring[0])
		tm.outer_radius = PORTAL_W * 0.5 * float(ring[1]) + 0.06
		tm.rings = 40
		tm.ring_segments = 8
		var t := _part(root, tm, mid, ring[2], Vector3(PI * 0.5, 0, 0), ring[3])
		t.scale = Vector3(1.0, 1.0, squash.y)  # (rotated up: its local z is the world's up)
	for side in [-1.0, 1.0]:  # stone feet either side, where the ring meets the ground
		_part(root, _cyl(0.16, 0.24, 0.4), Vector3(side * PORTAL_W * 0.46, 0.2, 0), Color(0.36, 0.32, 0.42))
		_part(root, SphereMesh.new(), Vector3(side * PORTAL_W * 0.46, 0.46, 0), tint, Vector3.ZERO, true).scale = Vector3.ONE * 0.16
	var swirl := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(PORTAL_W * 0.9, PORTAL_H * 0.9)
	swirl.mesh = q
	if _swirl_shader == null:
		_swirl_shader = Shader.new()
		_swirl_shader.code = SWIRL_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _swirl_shader
	mat.set_shader_parameter("hue", portal_hue(theme))
	swirl.material_override = mat
	swirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	swirl.position = mid
	root.add_child(swirl)
	_small_light(root, mid, mid.y, tint, 3.2)  # (a soft violet light on the ground round it)
	root.set_meta("middle", at + mid)
	return root


## Which way a node's portal faces: toward the first node of `type` (so you see into it walking up), else +z.
static func _towards(m: MapData, top: Vector3, type: String) -> float:
	for n: Dictionary in m.nodes:
		if str(n.get("type", "")) == type:
			var d := m.cell_top(m.node_cell(n)) - top
			if Vector2(d.x, d.z).length() > 0.1:
				return atan2(d.x, d.z)
	return 0.0


## The 2D ring's swirl (Portal3D.Swirl), as a shader on one quad: a deep middle and five rings of three
## arcs each, turning alternate ways, in the same colours.
const SWIRL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_opaque, shadows_disabled;
uniform float hue = 0.72;  // the world's colour (MapBuilder.PORTAL_HUES)

vec3 hsv(float h, float s, float v) {
	vec3 k = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	return v * mix(vec3(1.0), k, s);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	float a = atan(p.y, p.x);
	vec4 col = vec4(0.06, 0.03, 0.14, r < 0.82 ? 0.94 : 0.0);
	col.rgb += hsv(hue, 0.78, 0.45) * pow(max(0.0, 1.0 - r / 0.82), 2.0) * (0.6 + 0.4 * sin(TIME * 3.0));
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float rr = 0.42 + fi * 0.13;
		float w = (4.0 - fi * 0.4) / 36.0 * 0.5;
		if (abs(r - rr) < w) {
			float a0 = TIME * (1.6 + fi * 0.35) * (i % 2 == 0 ? 1.0 : -1.0);
			float seg_len = 6.2831853 / 3.0;
			float u = mod(a - a0, 6.2831853);
			float seg = floor(u / seg_len);
			if (u - seg * seg_len < 1.4) {
				col = vec4(hsv(fract(hue + fi * 0.06 + seg * 0.05), 0.7, 1.0), 0.9 - fi * 0.08);
			}
		}
	}
	if (col.a <= 0.01) { discard; }
	ALBEDO = col.rgb;
	ALPHA = col.a;
}
"""


## A round hay bale lying on its side (King Clucksworth's farmyard): straw-banded, its end a spiral.
static func hay(parent: Node3D, at: Vector3, c: Vector2i) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = float((c.x * 7 + c.y * 13) % 8) * PI / 8.0  # (each one turned its own way)
	parent.add_child(root)
	var straw := Color(0.93, 0.76, 0.34)
	_part(root, _cyl(0.38, 0.38, 0.8, 12), Vector3(0, 0.38, 0), straw, Vector3(PI * 0.5, 0, 0))
	for z in [-0.2, 0.2]:  # the twine round it
		_part(root, _cyl(0.395, 0.395, 0.05, 12), Vector3(0, 0.38, z), Color(0.62, 0.36, 0.18), Vector3(PI * 0.5, 0, 0))
	for side in [-1.0, 1.0]:  # the ends: rings of darker straw
		_part(root, _cyl(0.26, 0.26, 0.02, 10), Vector3(0, 0.38, side * 0.405), Color(0.78, 0.6, 0.24), Vector3(PI * 0.5, 0, 0))
		_part(root, _cyl(0.12, 0.12, 0.03, 8), Vector3(0, 0.38, side * 0.41), Color(0.68, 0.5, 0.2), Vector3(PI * 0.5, 0, 0))
	for i in 5:  # stray wisps on top
		var a := float(i) * 1.3 + float(c.x)
		_part(root, _cyl(0.012, 0.012, 0.22, 4), Vector3(cos(a) * 0.15, 0.76, sin(a) * 0.3), straw.lightened(0.15), Vector3(0.4 * sin(a), 0, 0.6 * cos(a)))


## A little red hen house: plank walls, a dark shingled roof, a round door with a ramp up to it, and a
## perch. `turn` in quarter turns.
static func coop(parent: Node3D, at: Vector3, turn: float) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = turn * PI * 0.5
	parent.add_child(root)
	var red := Color(0.76, 0.2, 0.18)
	var wood := Color(0.6, 0.42, 0.24)
	for side in [-1.0, 1.0]:  # stilts
		for z in [-0.4, 0.25]:
			_part(root, _cyl(0.05, 0.05, 0.3, 5), Vector3(side * 0.55, 0.15, z), wood)
	var body := BoxMesh.new()
	body.size = Vector3(1.3, 0.75, 0.9)
	_part(root, body, Vector3(0, 0.68, -0.08), red)
	for i in 4:  # white trim boards
		var b := BoxMesh.new()
		b.size = Vector3(1.32, 0.04, 0.92)
		_part(root, b, Vector3(0, 0.38 + i * 0.2, -0.08), Color(0.95, 0.92, 0.85) if i in [0, 3] else red.darkened(0.15))
	for side in [-1.0, 1.0]:  # the roof's two slopes
		var r := BoxMesh.new()
		r.size = Vector3(1.5, 0.06, 0.66)
		_part(root, r, Vector3(0, 1.22, -0.08 + side * 0.25), Color(0.32, 0.2, 0.16), Vector3(side * 0.62, 0, 0))
	var door := _part(root, _cyl(0.17, 0.17, 0.04, 10), Vector3(0, 0.66, 0.38), Color(0.12, 0.07, 0.06), Vector3(PI * 0.5, 0, 0))
	door.scale = Vector3(1.0, 1.0, 1.25)
	var ramp := BoxMesh.new()
	ramp.size = Vector3(0.3, 0.04, 0.6)
	_part(root, ramp, Vector3(0, 0.28, 0.62), wood, Vector3(0.75, 0, 0))
	_part(root, _cyl(0.03, 0.03, 0.9, 5), Vector3(0, 0.85, 0.46), wood, Vector3(0, 0, PI * 0.5))  # the perch
	_part(root, SphereMesh.new(), Vector3(0, 1.48, -0.08), Color(1.0, 0.82, 0.25), Vector3.ZERO, true).scale = Vector3.ONE * 0.12


## A tall pole flying the King's red and gold pennant, swaying a little (presentation).
static func banner(parent: Node3D, at: Vector3, c: Vector2i) -> void:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	_part(root, _cyl(0.05, 0.07, 2.3, 6), Vector3(0, 1.15, 0), Color(0.5, 0.38, 0.24))
	_part(root, SphereMesh.new(), Vector3(0, 2.34, 0), Color(1.0, 0.8, 0.25), Vector3.ZERO, true).scale = Vector3.ONE * 0.13
	var flag := Node3D.new()
	flag.position = Vector3(0, 2.05, 0)
	root.add_child(flag)
	var cloth := PrismMesh.new()
	cloth.size = Vector3(0.7, 0.9, 0.03)
	var f := _part(flag, cloth, Vector3(0.0, 0, 0), Color(0.82, 0.16, 0.2), Vector3(0, 0, -PI * 0.5))
	f.position = Vector3(0.45, -0.1, 0)
	var stripe := PrismMesh.new()
	stripe.size = Vector3(0.24, 0.3, 0.035)
	_part(flag, stripe, Vector3(0.3, -0.1, 0), Color(1.0, 0.82, 0.25), Vector3(0, 0, -PI * 0.5))
	flag.rotation.y = float((c.x * 5 + c.y * 3) % 6) * PI / 3.0
	var yaw := flag.rotation.y
	var sway := func() -> void:
		var t := flag.create_tween().set_loops()
		t.tween_property(flag, "rotation:y", yaw + 0.35, 1.6).set_trans(Tween.TRANS_SINE)
		t.tween_property(flag, "rotation:y", yaw - 0.35, 1.6).set_trans(Tween.TRANS_SINE)
	if flag.is_inside_tree():
		sway.call()
	else:
		flag.tree_entered.connect(sway, CONNECT_ONE_SHOT)


# --- newer props: little models from primitives (no textures) ---------------

static func _part(parent: Node3D, mesh: Mesh, at: Vector3, col: Color, rot := Vector3.ZERO, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := flat(col)
	if glow:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 1.1
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## The little props' plain shapes (a post, a cactus's arm), each size made once and shared: an island has thousands of
## them and a few dozen different ones. Never changed once made.
static var _shapes := {}


static func _shape(key: Array, make: Callable) -> PrimitiveMesh:
	var m: PrimitiveMesh = _shapes.get(key)
	if m == null:
		m = make.call()
		m.set_meta(&"shared", true)
		_shapes[key] = m
	return m


## A little prop made of plain shapes, as one mesh (built once, shared): `pieces` gives its [shape, transform, colour] each.
static var _pieced := {}
static var _pieced_mat: StandardMaterial3D


static func _of_pieces(parent: Node3D, key: String, at: Vector3, pieces: Callable) -> void:
	if not _pieced.has(key):
		var into: Array = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
		var paint := StandardMaterial3D.new()
		for piece: Array in pieces.call():
			paint.albedo_color = piece[2]
			bake_surface(into, piece[0], 0, piece[1], paint)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = into[0]
		arrays[Mesh.ARRAY_NORMAL] = into[1]
		arrays[Mesh.ARRAY_COLOR] = into[2]
		arrays[Mesh.ARRAY_INDEX] = into[3]
		_pieced[key] = keep_arrays(arrays)
	if _pieced_mat == null:
		_pieced_mat = flat(Color.WHITE)
		_pieced_mat.vertex_color_use_as_albedo = true
		_pieced_mat.vertex_color_is_srgb = VCOL_SRGB
	_pieced_mat.next_pass = InkLines.hull()  # (as the style is now)
	var mi := MeshInstance3D.new()
	mi.mesh = _pieced[key]
	mi.material_override = _pieced_mat
	mi.position = at
	parent.add_child(mi)


static func _cyl(top_r: float, bottom_r: float, h: float, seg := 7) -> CylinderMesh:
	return _shape([0, top_r, bottom_r, h, seg], _make_cyl.bind(top_r, bottom_r, h, seg)) as CylinderMesh


static func _make_cyl(top_r: float, bottom_r: float, h: float, seg: int) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	return cm


static func _ball(r: float, h: float, hemi := false) -> SphereMesh:
	return _shape([1, r, h, hemi], _make_ball.bind(r, h, hemi)) as SphereMesh


static func _make_ball(r: float, h: float, hemi: bool) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = h
	sm.radial_segments = 8
	sm.rings = 4
	sm.is_hemisphere = hemi
	return sm


static func _slab(size: Vector3) -> BoxMesh:
	return _shape([2, size], _make_slab.bind(size)) as BoxMesh


static func _make_slab(size: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	return bm


static func bush(parent: Node3D, at: Vector3, theme: String, c := Vector2i.ZERO) -> void:
	var mi := TreeModels.instance("bush", theme, c)
	mi.position = at
	parent.add_child(mi)


static func palm(parent: Node3D, at: Vector3, c := Vector2i.ZERO) -> void:
	var mi := TreeModels.instance("palm", "", c)
	mi.position = at
	parent.add_child(mi)


static func cactus(parent: Node3D, at: Vector3) -> void:
	_of_pieces(parent, "cactus", at, func() -> Array:
		var g := Color(0.33, 0.62, 0.34)
		var out: Array = [[_cyl(0.18, 0.2, 1.1), Transform3D(Basis.IDENTITY, Vector3(0, 0.55, 0)), g],
			[_ball(0.18, 0.36), Transform3D(Basis.IDENTITY, Vector3(0, 1.1, 0)), g]]
		for side: float in [-1.0, 1.0]:
			var y := 0.5 if side < 0.0 else 0.72
			out.append([_cyl(0.09, 0.09, 0.3), Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)), Vector3(side * 0.3, y, 0)), g])
			out.append([_cyl(0.09, 0.09, 0.34), Transform3D(Basis.IDENTITY, Vector3(side * 0.42, y + 0.17, 0)), g])
			out.append([_ball(0.09, 0.18), Transform3D(Basis.IDENTITY, Vector3(side * 0.42, y + 0.34, 0)), g])
		return out)


## A mushroom's cap: red, or (every other cell) purple. The 2D levels' island mushrooms match (IslandProp).
static func mushroom_cap(purple: bool) -> Color:
	return Color(0.6, 0.35, 0.85) if purple else Color(0.85, 0.25, 0.22)


## A giant mushroom: a smooth domed cap (lighter on top, deeper at its rim, curled under at the lip) spotted with
## white, gills fanning underneath, a stem that flares at its foot with a little skirt ring; some cells have a baby
## one at its foot. One vertex-coloured mesh (MapBuilder.merge_static batches it), built once per look.
static func mushroom(parent: Node3D, at: Vector3, c: Vector2i) -> void:
	var purple := (c.x + c.y) % 2 != 0
	var v := absi(hash(c * 11 + Vector2i(4, 7))) % 8  # (spot layouts; 6 and 7 have the baby)
	var key := "mushroom|%s|%d" % [purple, v]
	var cache := FlowerModels.meshes  # (cleared with the flowers' on shutdown)
	if not cache.has(key):
		FlowerModels.disk_read()
	if not cache.has(key):
		FlowerModels.built_new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(key)
		var cap := mushroom_cap(purple)
		_mushroom_into(st, Transform3D.IDENTITY, cap, rng, 7 + v % 4)
		if v >= 6:
			var a := rng.randf() * TAU
			var baby := Transform3D(Basis(Vector3(DetMath.cos(a + 1.5), 0, DetMath.sin(a + 1.5)), 0.22).scaled(Vector3.ONE * 0.36),
				Vector3(DetMath.cos(a) * 0.36, 0, DetMath.sin(a) * 0.36))
			_mushroom_into(st, baby, cap, rng, 4)
		st.index()
		cache[key] = keep_arrays(st.commit_to_arrays())
	var mi := MeshInstance3D.new()
	mi.mesh = cache[key]
	mi.material_override = TreeModels.material()
	mi.position = at
	parent.add_child(mi)


const MUSH_R := 0.5    # the cap's radius
const MUSH_H := 0.58   # its height above its rim
const MUSH_B := 0.64   # the rim's height


## One mushroom into `st` through `xf` (cap colour `cap`, `spots` white spots).
static func _mushroom_into(st: SurfaceTool, xf: Transform3D, cap: Color, rng: RandomNumberGenerator, spots: int) -> void:
	var seg := 22
	var cream := Color(0.95, 0.9, 0.78)
	var corner := func(p: Vector3, col: Color, n: Vector3) -> Array:
		return [xf * p, col, (xf.basis * n).normalized()]
	# the stem: a lathe, flared at the foot and under the cap
	var prof := [[0.2, 0.0], [0.165, 0.07], [0.135, 0.26], [0.125, 0.44], [0.14, 0.6], [0.17, 0.68]]
	var prev: Array = []
	for k in prof.size():
		var r: float = prof[k][0]
		var y: float = prof[k][1]
		var dr: float = (float(prof[mini(k + 1, prof.size() - 1)][0]) - float(prof[maxi(k - 1, 0)][0]))
		var dy: float = (float(prof[mini(k + 1, prof.size() - 1)][1]) - float(prof[maxi(k - 1, 0)][1]))
		var col := cream.darkened(0.2).lerp(cream.lightened(0.06), y / 0.68)
		var row: Array = []
		for j in 13:
			var a := TAU * float(j % 12) / 12.0
			var d := Vector3(cos(a), 0, sin(a))
			row.append(corner.call(d * r + Vector3(0, y, 0), col if j % 2 == 0 else col.darkened(0.04), (d * dy - Vector3(0, dr, 0)).normalized()))
		if not prev.is_empty():
			FlowerModels._strip(st, prev, row, false)
		prev = row
	# the skirt: a little frill ring round the stem, scalloped, two sided
	prev = []
	for k in 3:
		var r: float = [0.128, 0.19, 0.225][k]
		var y: float = [0.43, 0.37, 0.32][k]
		var row: Array = []
		for j in 25:
			var a := TAU * float(j % 24) / 24.0
			var d := Vector3(cos(a), 0, sin(a))
			var dip := 0.025 if k == 2 and j % 2 == 1 else 0.0
			row.append(corner.call(d * r + Vector3(0, y + dip, 0), Color(0.98, 0.96, 0.9).darkened(0.08 * k), (d * 0.7 + Vector3.UP).normalized()))
		if not prev.is_empty():
			FlowerModels._strip(st, prev, row, true)
		prev = row
	# the gills: underneath the cap, rays of light and dark from the stem out to the lip
	var inner: Array = []
	var outer: Array = []
	for j in seg * 2 + 1:
		var a := TAU * float(j % (seg * 2)) / float(seg * 2)
		var d := Vector3(cos(a), 0, sin(a))
		var g := Color(0.9, 0.8, 0.66) if j % 2 == 0 else Color(0.7, 0.58, 0.46)
		inner.append(corner.call(d * 0.16 + Vector3(0, MUSH_B + 0.06, 0), g.darkened(0.25), Vector3.DOWN))
		outer.append(corner.call(d * (MUSH_R - 0.04) + Vector3(0, MUSH_B - 0.03, 0), g, Vector3.DOWN))
	FlowerModels._strip(st, inner, outer, false)
	# the cap: a squashed dome, its lip curled under to meet the gills
	var lip: Array = []
	for j in seg * 2 + 1:
		var a := TAU * float(j % (seg * 2)) / float(seg * 2)
		var d := Vector3(cos(a), 0, sin(a))
		lip.append(corner.call(d * (MUSH_R - 0.04) + Vector3(0, MUSH_B - 0.03, 0), cap.darkened(0.4), (d - Vector3.UP).normalized()))
	prev = lip
	var rings := 8
	for k in rings + 1:
		var lat := PI * 0.5 * float(k) / float(rings)
		var row: Array = []
		if k == rings:
			row.append(corner.call(_cap_at(Vector3.UP), cap.lightened(0.24), Vector3.UP))
		else:
			var f := float(k) / float(rings)
			var col := cap.darkened(0.3 * (1.0 - f) * (1.0 - f)).lightened(0.24 * f * f)
			for j in seg * 2 + 1:
				var a := TAU * float(j % (seg * 2)) / float(seg * 2)
				var u := Vector3(cos(a) * cos(lat), sin(lat), sin(a) * cos(lat))
				row.append(corner.call(_cap_at(u), col, _cap_normal(u)))
		FlowerModels._strip(st, prev, row, false)
		prev = row
	# the spots: white, of all sizes, lying on the cap (never overlapping)
	var placed: Array[Vector3] = []
	var tries := 0
	var a0 := rng.randf() * TAU
	while placed.size() < spots and tries < 200:  # (round a golden spiral, jiggled: all the way round, none overlapping)
		tries += 1
		var sr := rng.randf_range(0.06, 0.13)
		var f := fposmod(tries * 0.618034 + a0, 1.0)
		var lat := 0.2 + 1.2 * f + rng.randf_range(-0.1, 0.1)
		var a := a0 + tries * 2.39996 + rng.randf_range(-0.3, 0.3)
		var u0 := Vector3(cos(a) * cos(lat), sin(lat), sin(a) * cos(lat))
		var ang := sr / MUSH_R
		if placed.any(func(o: Vector3) -> bool: return o.angle_to(u0) < ang + 0.07 + 0.05):
			continue
		placed.append(u0)
		var t1 := FlowerModels._perp(u0)
		var t2 := u0.cross(t1)
		var n0 := _cap_normal(u0)
		var white := Color(0.99, 0.98, 0.94)
		var mid: Array = [corner.call(_cap_at(u0) + n0 * (0.012 + sr * 0.2), white, n0)]
		var top_ring: Array = []
		var edge: Array = []
		for j in 11:
			var b := TAU * float(j % 10) / 10.0
			var wob := 1.0 + 0.12 * sin(b * 3.0 + sr * 40.0)  # (not quite round)
			var u := (u0 + (t1 * cos(b) + t2 * sin(b)) * ang * wob).normalized()
			var n := _cap_normal(u)
			top_ring.append(corner.call(_cap_at(u) + n * 0.012, white.darkened(0.04), (n * 2.0 + (u - u0).normalized()).normalized()))
			var ue := (u0 + (t1 * cos(b) + t2 * sin(b)) * ang * wob * 1.12).normalized()
			edge.append(corner.call(_cap_at(ue) + _cap_normal(ue) * 0.002, Color(0.86, 0.84, 0.8), _cap_normal(ue)))
		FlowerModels._strip(st, mid, top_ring, false)
		FlowerModels._strip(st, top_ring, edge, false)


## A point on the mushroom cap's dome, from a direction on the unit half sphere.
static func _cap_at(u: Vector3) -> Vector3:
	return Vector3(u.x * MUSH_R, MUSH_B + u.y * MUSH_H, u.z * MUSH_R)


static func _cap_normal(u: Vector3) -> Vector3:
	return Vector3(u.x / MUSH_R, u.y / MUSH_H, u.z / MUSH_R).normalized()


static func crystal(parent: Node3D, at: Vector3, c: Vector2i) -> void:
	var cols := [Color(0.62, 0.45, 1.0), Color(0.35, 0.8, 1.0), Color(1.0, 0.45, 0.85)]
	var col: Color = cols[(c.x * 3 + c.y) % 3]
	_part(parent, _cyl(0.0, 0.17, 0.95, 5), at + Vector3(0, 0.47, 0), col, Vector3.ZERO, true)
	_part(parent, _cyl(0.0, 0.12, 0.6, 5), at + Vector3(0.22, 0.28, 0.08), col.lightened(0.2), Vector3(0, 0, -0.4), true)
	_part(parent, _cyl(0.0, 0.11, 0.55, 5), at + Vector3(-0.2, 0.26, -0.05), col.darkened(0.1), Vector3(0.2, 0, 0.45), true)


static func fence(parent: Node3D, at: Vector3, across: bool) -> void:
	_of_pieces(parent, "fence|%s" % across, at, func() -> Array:
		var wood := Color(0.62, 0.44, 0.26)
		var axis := Vector3(0, 0, 1) if across else Vector3(1, 0, 0)
		var out: Array = []
		for k: float in [-0.85, 0.0, 0.85]:
			out.append([_slab(Vector3(0.12, 0.7, 0.12)), Transform3D(Basis.IDENTITY, axis * k + Vector3(0, 0.35, 0)), wood.darkened(0.1)])
		var rail := Vector3(0.06, 0.08, 1.9) if across else Vector3(1.9, 0.08, 0.06)
		for y: float in [0.28, 0.55]:
			out.append([_slab(rail), Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), wood])
		return out)


static func lamp(parent: Node3D, at: Vector3) -> void:
	var iron := Color(0.2, 0.2, 0.25)
	_part(parent, _cyl(0.05, 0.07, 1.3), at + Vector3(0, 0.65, 0), iron)
	_part(parent, _slab(Vector3(0.24, 0.06, 0.24)), at + Vector3(0, 1.52, 0), iron)
	_part(parent, _ball(0.13, 0.26), at + Vector3(0, 1.38, 0), Color(1.0, 0.85, 0.45), Vector3.ZERO, true)
	_small_light(parent, at + Vector3(0, 1.38, 0), 1.38, Color(1.0, 0.82, 0.5), 3.0)


static var _pool_mats := {}   # colour -> the painted pool of light's material


## A little light at `at`, `high` above the ground. On a phone: a pool of light painted on the ground. (A real one
## makes the browser build every shader near it a second time, all at once as it comes into view: a second's freeze
## on a fast PC walking up to the first level's portal. And each pixel near it is then lit twice.)
static func _small_light(parent: Node3D, at: Vector3, high: float, colour: Color, reach: float) -> void:
	if not Session.phone_web():
		var light := OmniLight3D.new()
		light.light_color = colour
		light.light_energy = 0.9
		light.omni_range = reach
		light.position = at
		parent.add_child(light)
		return
	if not _pool_mats.has(colour):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.34), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_texture = tex
		mat.albedo_color = colour
		_pool_mats[colour] = mat
	var pool := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * reach * 1.7
	pool.mesh = quad
	pool.material_override = _pool_mats[colour]
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.position = at + Vector3(0, 0.07 - high, 0)
	parent.add_child(pool)


## A gravestone. With words (a memorial: "text"), a bigger, paler stone with them carved on its face.
static func grave(parent: Node3D, at: Vector3, words := "") -> void:
	if words == "":  # (a stone cross on a low plinth)
		var stone := Color(0.55, 0.56, 0.6)
		_part(parent, _slab(Vector3(0.8, 0.08, 0.42)), at + Vector3(0, 0.04, 0), stone.darkened(0.2))
		_part(parent, _slab(Vector3(0.5, 0.2, 0.3)), at + Vector3(0, 0.18, 0), stone.darkened(0.1))
		_part(parent, _slab(Vector3(0.16, 0.86, 0.16)), at + Vector3(0, 0.71, 0), stone)
		_part(parent, _slab(Vector3(0.58, 0.15, 0.16)), at + Vector3(0, 0.88, 0), stone)
		return
	var marble := Color(0.86, 0.85, 0.82)
	_part(parent, _slab(Vector3(1.2, 0.12, 0.6)), at + Vector3(0, 0.06, 0), marble.darkened(0.25))
	_part(parent, _slab(Vector3(1.0, 0.1, 0.42)), at + Vector3(0, 0.17, 0), marble.darkened(0.12))
	_part(parent, _slab(Vector3(0.84, 0.66, 0.18)), at + Vector3(0, 0.55, 0), marble)
	_part(parent, _cyl(0.42, 0.42, 0.18, 14), at + Vector3(0, 0.88, 0), marble, Vector3(PI * 0.5, 0, 0))
	var carved := Label3D.new()  # (carved into its face: dark letters, not a floating sign)
	var font := load("res://assets/gen/hud_font.fnt") as Font
	if font:
		carved.font = font
	carved.text = words
	carved.font_size = 40
	carved.outline_size = 0
	carved.pixel_size = 0.0052
	carved.width = 150.0
	carved.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	carved.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	carved.modulate = Color(0.25, 0.24, 0.27)
	carved.position = at + Vector3(0, 0.66, 0.095)
	parent.add_child(carved)
	var over := label(parent, at + Vector3(0, 1.75, 0), words, 24)  # (and over it, readable from the camera)
	over.modulate = Color(1.0, 1.0, 0.95)


## A wooden cross (the islands' high places: hilltop): weathered posts on a mound of stones, flowers at its foot.
static func cross(parent: Node3D, at: Vector3, verse: Array = []) -> void:
	var wood := Color(0.52, 0.34, 0.2)
	var stone := Color(0.6, 0.6, 0.62)
	_part(parent, _cyl(0.55, 0.75, 0.3, 9), at + Vector3(0, 0.15, 0), stone.darkened(0.15))
	_part(parent, _cyl(0.3, 0.45, 0.2, 8), at + Vector3(0, 0.38, 0), stone)
	_part(parent, _slab(Vector3(0.22, 2.5, 0.2)), at + Vector3(0, 1.5, 0), wood)
	_part(parent, _slab(Vector3(1.25, 0.2, 0.19)), at + Vector3(0, 2.15, 0), wood.lightened(0.06))
	_part(parent, _slab(Vector3(0.24, 0.06, 0.22)), at + Vector3(0, 2.76, 0), wood.darkened(0.25))  # (its weathered top)
	for f: Array in [[Vector3(0.42, 0.33, 0.18), Color(1.0, 0.95, 0.85)], [Vector3(-0.36, 0.33, 0.28), Color(1.0, 0.82, 0.35)],
			[Vector3(0.1, 0.33, -0.44), Color(1.0, 0.95, 0.85)]]:
		_part(parent, _cyl(0.07, 0.07, 0.07, 6), at + (f[0] as Vector3), f[1] as Color)
	if not verse.is_empty():  # (its verse over it, readable from the camera, as the memorial's words are)
		var over := label(parent, at + Vector3(0, 3.5, 0), "%s\n%s" % verse, 20)
		over.width = 520.0
		over.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		over.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## The hilltop cross's glory: a soft golden glow behind it (a camera-facing quad, additive, no light: cheap on a
## phone) and three white doves circling over it. Presentation only.
class Glory extends Node3D:
	var _doves: Array[Node3D] = []
	var _t := 0.0

	func _init(at: Vector3) -> void:
		name = "Glory"
		position = at
		var glow := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(4.2, 4.2)
		glow.mesh = q
		glow.position = Vector3(0, 2.1, 0)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = _glow_shader()
		glow.material_override = mat
		add_child(glow)
		for i in 3:
			var dove := Node3D.new()
			var white := Color(0.98, 0.98, 1.0)
			MapBuilder._part(dove, MapBuilder._slab(Vector3(0.26, 0.12, 0.12)), Vector3.ZERO, white)                       # body
			MapBuilder._part(dove, MapBuilder._slab(Vector3(0.1, 0.1, 0.1)), Vector3(0.16, 0.05, 0), white)                # head
			MapBuilder._part(dove, MapBuilder._slab(Vector3(0.06, 0.03, 0.04)), Vector3(0.23, 0.04, 0), Color(1.0, 0.7, 0.3))  # beak
			MapBuilder._part(dove, MapBuilder._slab(Vector3(0.1, 0.03, 0.12)), Vector3(-0.17, 0.02, 0), white.darkened(0.08))  # tail
			for side in [-1.0, 1.0]:
				MapBuilder._part(dove, MapBuilder._slab(Vector3(0.14, 0.03, 0.26)), Vector3(0.0, 0.05, side * 0.18), white.darkened(0.04))  # wings
			add_child(dove)
			_doves.append(dove)

	func _process(delta: float) -> void:
		_t += delta
		for i in _doves.size():
			var a := _t * 0.55 + TAU * float(i) / float(_doves.size())
			var r := 1.7 + 0.25 * sin(_t * 0.8 + float(i))
			var d := _doves[i]
			d.position = Vector3(cos(a) * r, 3.4 + 0.3 * sin(_t * 1.3 + float(i) * 2.0), sin(a) * r)
			d.rotation = Vector3(0.0, -a - PI * 0.5 + PI, 0.25 * sin(_t * 7.0 + float(i)))

	static var _shader_res: Shader

	static func _glow_shader() -> Shader:
		if _shader_res == null:
			_shader_res = Shader.new()
			_shader_res.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float glow = pow(clamp(1.0 - r, 0.0, 1.0), 2.2);
	float a = atan(q.y, q.x);
	float rays = 0.5 + 0.5 * sin(a * 12.0 + TIME * 0.6);
	float k = glow * (0.55 + 0.45 * rays * smoothstep(0.1, 0.5, r));
	ALBEDO = vec3(1.0, 0.82, 0.4) * k * 0.7;
}
"""
		return _shader_res


## The island's highest dry, flat cell with nothing on it (Vector2i(-1, -1): none): where its cross stands.
static func hilltop(m: MapData) -> Vector2i:
	var used := {}
	for p: Dictionary in m.props + m.entity_props():
		used[m.node_cell(p)] = true
	for n: Dictionary in m.nodes:
		used[m.node_cell(n)] = true
	for e: Dictionary in m.entities:
		used[m.node_cell(e)] = true
	var best := Vector2i(-1, -1)
	var best_h := -1000000
	for z in range(1, m.depth - 1):
		for x in range(1, m.width - 1):
			var h := m.height_at(x, z)
			if h <= best_h or not m.has_land(x, z) or used.has(Vector2i(x, z)):
				continue
			var k := m.corners(x, z)
			if maxf(maxf(k[0], k[1]), maxf(k[2], k[3])) - minf(minf(k[0], k[1]), minf(k[2], k[3])) > 0.6:
				continue  # (not on a steep slope: it stands upright on level ground)
			best = Vector2i(x, z)
			best_h = h
	return best


static func signpost(parent: Node3D, at: Vector3, text: String) -> void:
	var wood := Color(0.62, 0.44, 0.26)
	_part(parent, _slab(Vector3(0.1, 1.1, 0.1)), at + Vector3(0, 0.55, 0), wood.darkened(0.15))
	_part(parent, _slab(Vector3(0.9, 0.45, 0.08)), at + Vector3(0, 0.95, 0.06), wood)
	if text != "":
		label(parent, at + Vector3(0, 1.6, 0.1), text, 26)


static func flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.55  # (toon: one soft cel step, as the trees - TreeModels.material)
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.metallic_specular = 0.1
	m.next_pass = InkLines.hull()  # (an ink line round each little prop: InkLines)
	return m


# ============================================================================
# Terrain
# ============================================================================

## Returns {mesh: MeshInstance3D, body: StaticBody3D (null without `with_body`)}.
## `shores`: MapShores draws the water's edges (the sea's coast, the pools' banks), so the square walls down into the
## water and the pools' floors are left out of the picture (kept in the body: rays still find them).
static func terrain(m: MapData, with_body := true, rect := Rect2i(), fresh := true, shores := false) -> Dictionary:
	if fresh or _chunk_sea.is_empty() or _chunk_sea[0] != m:  # (chunks after the first: the island's shape as it was)
		m.refresh_shape()
		_chunk_sea = [m, m.sea_y() - 0.85, null]
	var area := rect.intersection(Rect2i(0, 0, m.width, m.depth)) if rect.has_area() else Rect2i(0, 0, m.width, m.depth)
	var whole_key := 0
	if not rect.has_area() and fresh:  # (the whole island, as built before this session: again at once - _whole)
		whole_key = whole_key_of(m, [with_body, shores])
		if not _whole.has(whole_key):
			IslandBake.ground(m, whole_key)
		var hit: Dictionary = _whole.get(whole_key, {})
		if not hit.is_empty():
			if m._kstore.is_empty():  # (and the cells' corners, worked out from the same: kept with it)
				m._kstore = (hit.k as Array).duplicate()
				m._vval = hit.v
			m.ready_made = hit.get("ready", {})
			return _from_whole(hit)
	var sea_bottom: float = _chunk_sea[1]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each cell's top is its four corners (MapData.corners: flat, or sloped - smooth hills, a ramp), and each
	# side drops from this cell's edge to the neighbour's edge, a step-tall strip at a time (the top strip
	# with the grass lip), so slopes and blocks meet with no gaps.
	var edges := {Vector2i(0, -1): [0, 1, 3, 2], Vector2i(1, 0): [1, 2, 0, 3], Vector2i(0, 1): [2, 3, 1, 0], Vector2i(-1, 0): [3, 0, 2, 1]}
	var smooth_n := _smooth_normals(m, area.grow(1)) if m.has_relief() else {}
	var layers := blend_layers(m)  # (the open islands: their grounds blended by the terrain shader)
	var stb: SurfaceTool = null
	if not layers.is_empty():
		stb = SurfaceTool.new()
		stb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var known_wt: Array = []  # (each grid corner's blend, worked out once: six corners a cell ask, four cells share one)
	known_wt.resize((m.width + 1) * (m.depth + 1))
	var hid: SurfaceTool = null  # (shores: what's left out of the picture, for the body)
	if shores and with_body:
		hid = SurfaceTool.new()
		hid.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var g := m.ground_at(x, z)
			if g == "." or g == MapData.CRUMBLE:  # (a crumble cell's slab is its own body: crumble_slab)
				continue
			var k := m.corners(x, z)  # (a pool: its floor, down under the water)
			var x0 := x * CELL
			var z0 := z * CELL
			var x1 := x0 + CELL
			var z1 := z0 + CELL
			var pts: Array[Vector3] = [Vector3(x0, k[0] * STEP, z0), Vector3(x1, k[1] * STEP, z0), Vector3(x1, k[2] * STEP, z1), Vector3(x0, k[3] * STEP, z1)]
			var n_top := ((pts[3] - pts[0]).cross(pts[1] - pts[0])).normalized()
			if n_top.y < 0.0:
				n_top = -n_top
			var pool := m.is_pool(x, z)
			if shores and pool:  # (its bowl is MapShores')
				if hid != null:
					quad(hid, pts[0], pts[1], pts[2], pts[3], Vector3.UP, "grass_top", 1.0)
			elif smooth_n.is_empty():
				quad(st, pts[0], pts[1], pts[2], pts[3], n_top if n_top != Vector3.ZERO else Vector3.UP, TOP.get(g, "grass_top"), 1.0,
					int(CONVEYOR_TURN.get(g, 0)))
			else:  # (relief: shaded smooth over the hills, and a slope too steep to walk is rock)
				var ns: Array[Vector3] = []
				for i in 4:
					ns.append(smooth_n.get(_vkey(pts[i]), n_top))
				if stb != null and layers.has(g):
					var vx := [x, x + 1, x + 1, x]
					var vz := [z, z, z + 1, z + 1]
					for i in [0, 1, 2, 0, 2, 3]:
						var wi: int = vz[i] * (m.width + 1) + vx[i]
						if known_wt[wi] == null:
							known_wt[wi] = _blend_weights(m, layers, vx[i], vz[i])
						var wt: PackedFloat32Array = known_wt[wi]
						stb.set_normal(ns[i])
						stb.set_color(Color(wt[1], wt[2], wt[3], wt[4]))
						stb.set_uv2(Vector2(wt[5], wt[6]))
						stb.add_vertex(pts[i])
				else:
					var steep := n_top.y < CLIFF_NY and not CONVEYOR_TURN.has(g)
					quad_n(st, pts, ns, CLIFF.get(g, "rock_side") if steep else TOP.get(g, "grass_top"), int(CONVEYOR_TURN.get(g, 0)))
			for dir: Vector2i in edges:
				var e: Array = edges[dir]  # this cell's corners on that edge (a, b), and the neighbour's facing them
				var nx: int = x + dir.x
				var nz: int = z + dir.y
				var ta := k[e[0]]
				var tb := k[e[1]]
				var ba: float
				var bb: float
				# (shores: the walls down into the sea and into a pool, and a pool's own, are the shore's skirt and bowl)
				var into := shores and (pool or not m.has_ground(nx, nz) or m.is_pool(nx, nz))
				var out := st if not into else hid
				if into and hid == null:
					continue
				if m.has_ground(nx, nz) and not m.is_crumble(nx, nz):  # (beside a crumble slab: the drop under it shows)
					var nk := m.corners(nx, nz)
					ba = nk[e[2]]
					bb = nk[e[3]]
				else:
					ba = sea_bottom / STEP  # (the sea: down to under the water)
					bb = ba
				if ta <= ba + 0.001 and tb <= bb + 0.001:
					continue
				var a: Vector3 = pts[e[0]]
				var b: Vector3 = pts[e[1]]
				var top_k := ceilf(maxf(ta, tb) - 0.001)
				var bot_k := floorf(minf(ba, bb) + 0.001)
				var lvl := top_k
				while lvl > bot_k:
					var at_top := minf(lvl, ta)
					var bt_top := minf(lvl, tb)
					var ab := maxf(lvl - 1.0, ba)
					var bbot := maxf(lvl - 1.0, bb)
					if at_top > ab + 0.001 or bt_top > bbot + 0.001:
						ab = minf(ab, at_top)
						bbot = minf(bbot, bt_top)
						var tile: String = SIDE.get(g, "dirt_side") if lvl == top_k else SIDE_PLAIN.get(g, SIDE.get(g, "dirt_side"))
						var span := maxf(at_top - ab, bt_top - bbot) * STEP
						quad(out, Vector3(a.x, at_top * STEP, a.z), Vector3(b.x, bt_top * STEP, b.z), Vector3(b.x, bbot * STEP, b.z),
							Vector3(a.x, ab * STEP, a.z), Vector3(dir.x, 0, dir.y), tile, span / CELL * 3.3)
					lvl -= 1.0
	var mi := MeshInstance3D.new()
	var plain := st.commit_to_arrays()
	var blended := stb.commit_to_arrays() if stb != null else []
	var has_plain := _has_verts(plain)
	var has_blend := _has_verts(blended)
	if has_plain or has_blend:  # (its baked shade: creases, cliff feet and the ground under trees darker - _bake_ao)
		var field := _ao_field(m, area)
		if has_plain:
			_bake_ao(plain, field, false)
		if has_blend:
			_bake_ao(blended, field, true)
	var mesh: ArrayMesh = null
	if has_plain or has_blend:  # (a chunk of the World Editor's can be all sea, or all blended ground)
		mesh = ArrayMesh.new()
		if has_plain:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plain)
		if has_blend:  # (a second surface, with the shader)
			if has_plain:
				mesh.surface_set_material(0, atlas_ao_material())
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, blended)
			if fresh or _chunk_sea[2] == null:
				_chunk_sea[2] = terrain_material(m, layers)
			mesh.surface_set_material(mesh.get_surface_count() - 1, _chunk_sea[2])
		else:
			mi.material_override = atlas_ao_material()
		mi.mesh = mesh
	var body: StaticBody3D = null
	if with_body and mesh != null:
		body = StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var whole := mesh
		if hid != null:
			var left := hid.commit_to_arrays()
			if _has_verts(left):
				whole = mesh.duplicate() as ArrayMesh
				whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, left)
		cs.shape = whole.create_trimesh_shape()
		body.add_child(cs)
	if whole_key != 0:
		keep_whole(whole_key, {"mesh": mesh, "blend": _chunk_sea[2] if has_blend else null, "k": m._kstore, "v": m._vval,
			"shape": (body.get_child(0) as CollisionShape3D).shape if body != null else null})
	return {"mesh": mi, "body": body, "whole": _whole.get(whole_key, {})}


## Whole islands' terrain already built this session (key: whole_key_of): coming back to an island from a level
## builds it all again, and the ground's mesh and its collision shape - the same as last time unless the island
## changed - were a big part of the wait. {mesh, blend: its blended ground's material or null, shape}.
static var _whole := {}


static func keep_whole(key: int, made: Dictionary) -> void:
	if _whole.size() >= 8:
		_whole.clear()
	_whole[key] = made


## A key for everything an island's ground is built from (and `more`): any change to it, a different key.
static func whole_key_of(m: MapData, more: Array) -> int:
	return hash([m.path, m.theme, m.width, m.depth, m.heights, m.relief, m.ground, m.nodes, m.props, m.extra, Art.map_path(), more])


## terrain()'s ground cut into regions (split_regions): as made ahead (IslandBake) or on an earlier visit, or cut now and kept.
static func land_regions(t: Dictionary) -> Node3D:
	var hit: Dictionary = t.get("whole", {})
	if not hit.has("regions"):
		var cut := split_regions(t.mesh as MeshInstance3D)
		if not hit.is_empty():
			hit.regions = []
			for r: MeshInstance3D in cut.get_children():
				var blended: Array[bool] = []  # (each surface: the blended ground, or the plain?)
				for s in r.mesh.get_surface_count():
					blended.append(hit.blend != null and r.mesh.surface_get_material(s) == hit.blend)
				hit.regions.append([String(r.name), r.mesh, blended])
		return cut
	(t.mesh as Node).free()
	var root := Node3D.new()
	for of: Array in hit.regions:
		var r := MeshInstance3D.new()
		r.name = of[0]
		var mesh: ArrayMesh = of[1]
		if hit.blend == null:
			r.material_override = atlas_ao_material()
		else:
			for s in mesh.get_surface_count():
				mesh.surface_set_material(s, hit.blend if of[2][s] else atlas_ao_material())
		r.mesh = mesh
		root.add_child(r)
	return root


static func _from_whole(hit: Dictionary) -> Dictionary:
	var mi := MeshInstance3D.new()
	var mesh: ArrayMesh = hit.mesh
	var blend: ShaderMaterial = hit.blend
	if blend != null:  # (the materials as they'd be made now: the style may have changed since)
		restyle_terrain_material(blend)
		_chunk_sea[2] = blend
	if mesh != null:  # (made ahead, it's only in its regions: land_regions)
		if blend == null:
			mi.material_override = atlas_ao_material()
		elif mesh.get_surface_count() > 1:
			mesh.surface_set_material(0, atlas_ao_material())
		mi.mesh = mesh
	var body: StaticBody3D = null
	if hit.shape != null:
		body = StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = hit.shape
		body.add_child(cs)
	return {"mesh": mi, "body": body, "whole": hit}


## Baked ambient occlusion (the islands' "baked lighting": a runtime-built terrain can't take a lightmap, so its shade
## is worked out once as it's built and rides in its vertices, costing nothing to draw - in the browser too). Each
## grid corner's height against the average round it: a vertex lower than its surroundings (a cliff's foot, the bottom
## of a step, a valley, the lower part of a cliff face) is darker, with the shade leaning plum like the ink sheets'
## shadows; the ground round trees, rocks and bushes darker too. Flat ground and even slopes are untouched.
const AO_DEEP := 0.5    # the most a crease darkens (0..1)
const AO_REACH := 1.5   # world units below its surroundings for the full shade
const AO_TINT := [1.0, 1.12, 0.78]  # (how fast red, green and blue go: blue least, so the shade leans plum)
const AO_PROPS := {"tree": 0.26, "pine": 0.26, "palm": 0.16, "bush": 0.14, "rock": 0.12, "hedge": 0.18, "world_tree": 0.34,
	"grove_tree": 0.3}


## The heights and shade round `area`'s grid corners: {a: the cells covered, w, d: corners across, avg: each corner's
## surroundings' average height (-1e9: no ground), shade: the trees' shade there}.
static func _ao_field(m: MapData, area: Rect2i) -> Dictionary:
	var a := area.grow(2).intersection(Rect2i(0, 0, m.width, m.depth))
	var w := a.size.x + 1
	var d := a.size.y + 1
	var h := PackedFloat32Array()
	h.resize(w * d)
	h.fill(-1e9)
	for z in range(a.position.y, a.end.y):
		for x in range(a.position.x, a.end.x):
			if m.ground_at(x, z) == ".":
				continue
			var k := m.corners(x, z)
			var i0 := (z - a.position.y) * w + (x - a.position.x)
			var at: Array[int] = [i0, i0 + 1, i0 + w + 1, i0 + w]
			for i in 4:
				h[at[i]] = maxf(h[at[i]], float(k[i]) * STEP)
	var avg := PackedFloat32Array()
	avg.resize(w * d)
	for lz in d:
		for lx in w:
			var i := lz * w + lx
			if h[i] < -1e8:
				avg[i] = -1e9
				continue
			var sum := 0.0
			var n := 0
			for oz in range(maxi(lz - 1, 0), mini(lz + 2, d)):
				for ox in range(maxi(lx - 1, 0), mini(lx + 2, w)):
					var hv := h[oz * w + ox]
					if hv > -1e8:
						sum += hv
						n += 1
			avg[i] = sum / n
	var shade := PackedFloat32Array()
	shade.resize(w * d)
	shade.fill(0.0)
	for p: Variant in m.props:
		if not p is Dictionary or not AO_PROPS.has(str((p as Dictionary).get("type", ""))):
			continue
		var c := m.node_cell(p)
		if not a.grow(1).has_point(c):
			continue
		var amount: float = AO_PROPS[str(p.type)]
		for oz in range(-1, 3):  # (its own cell's corners full, the ring round them half)
			for ox in range(-1, 3):
				var lx := c.x - a.position.x + ox
				var lz := c.y - a.position.y + oz
				if lx < 0 or lz < 0 or lx >= w or lz >= d:
					continue
				var inner := ox >= 0 and ox <= 1 and oz >= 0 and oz <= 1
				var j := lz * w + lx
				shade[j] = 1.0 - (1.0 - shade[j]) * (1.0 - amount * (1.0 if inner else 0.45))
	return {"a": a, "w": w, "d": d, "avg": avg, "shade": shade}


## Puts the shade into a surface's arrays: its vertex colours (white: none), or (`as_uv`, the blended ground, whose
## colours carry its layers) UV.x as how much shade (0: none - so a surface without it is never darkened).
static func _bake_ao(arrays: Array, f: Dictionary, as_uv: bool) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var a: Rect2i = f.a
	var w: int = f.w
	var d: int = f.d
	var avg: PackedFloat32Array = f.avg
	var shade: PackedFloat32Array = f.shade
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	if as_uv:
		uvs.resize(verts.size())
	else:
		cols.resize(verts.size())
	var tr: float = AO_TINT[0]
	var tg: float = AO_TINT[1]
	var tb: float = AO_TINT[2]
	for i in verts.size():
		var v := verts[i]
		var j := clampi(roundi(v.z / CELL) - a.position.y, 0, d - 1) * w + clampi(roundi(v.x / CELL) - a.position.x, 0, w - 1)
		var occ := 0.0
		if avg[j] > -1e8:
			occ = AO_DEEP * smoothstep(0.0, AO_REACH, avg[j] - v.y)
		occ = 1.0 - (1.0 - occ) * (1.0 - shade[j])
		if as_uv:
			uvs[i] = Vector2(occ, 0.0)
		else:
			cols[i] = Color(clampf(1.0 - occ * tr, 0.0, 1.0), clampf(1.0 - occ * tg, 0.0, 1.0), clampf(1.0 - occ * tb, 0.0, 1.0))
	if as_uv:
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	else:
		arrays[Mesh.ARRAY_COLOR] = cols


## The terrain as chunks of GRASS_CHUNK cells a side ("T_cx_cz" under one "Terrain" node), for the World
## Editor: an edit rebuilds only the chunks it touched (terrain_chunk).
static func _has_verts(arrays: Array) -> bool:
	return arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array 		and (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 0


static var _chunk_sea: Array = []  # [map, the sea's bottom, the blended ground's material]: shared by one go's chunks


const SHORES := true  # the water's edges drawn smooth (MapShores); off: the cells' square walls and pool corners


static func terrain_chunks(m: MapData) -> Node3D:
	var root := Node3D.new()
	root.name = "TerrainChunks"
	var first := true
	for cz in range(0, m.depth, GRASS_CHUNK):
		for cx in range(0, m.width, GRASS_CHUNK):
			root.add_child(terrain_chunk(m, cx / GRASS_CHUNK, cz / GRASS_CHUNK, first))
			first = false
	return root


## One chunk; `fresh`: the map changed since the last chunk (its shape worked out again).
static func terrain_chunk(m: MapData, cx: int, cz: int, fresh := true) -> MeshInstance3D:
	var mi: MeshInstance3D = terrain(m, false, Rect2i(cx * GRASS_CHUNK, cz * GRASS_CHUNK, GRASS_CHUNK, GRASS_CHUNK), fresh).mesh
	mi.name = "T_%d_%d" % [cx, cz]
	return mi


## The open islands' blended grounds ("blend": {"layers": seven ground chars - main, alt, alt2, road, coast, rock,
## cap, a space for none - "cap": the world height snow starts}): ground char -> its layer. Empty: no blending.
static func blend_layers(m: MapData) -> Dictionary:
	var b: Variant = m.extra.get("blend")
	if not m.has_relief() or not b is Dictionary:
		return {}
	var chars := str((b as Dictionary).get("layers", ""))
	var out := {}
	for i in mini(chars.length(), 7):
		if chars[i] != " " and not out.has(chars[i]):
			out[chars[i]] = i
	return out


## How much of each layer meets at grid corner (vx, vz): the cells round it, a quarter each.
static func _blend_weights(m: MapData, layers: Dictionary, vx: int, vz: int) -> PackedFloat32Array:
	var wt := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
	var n := 0
	for c: Vector2i in [Vector2i(vx - 1, vz - 1), Vector2i(vx, vz - 1), Vector2i(vx - 1, vz), Vector2i(vx, vz)]:
		var g := m.ground_at(c.x, c.y)
		if layers.has(g):
			wt[int(layers[g])] += 1.0
			n += 1
	if n > 0:
		for i in 7:
			wt[i] /= n
	return wt


static var _terrain_shader: Shader
## Each theme's rock (the terrain shader draws it): its light and its dark.
const ROCK_COLOURS := {"meadow": [Color(0.64, 0.6, 0.55), Color(0.36, 0.33, 0.31)],
	"snow": [Color(0.62, 0.66, 0.72), Color(0.32, 0.35, 0.42)], "haunt": [Color(0.46, 0.42, 0.52), Color(0.22, 0.2, 0.27)],
	"castle": [Color(0.4, 0.36, 0.36), Color(0.16, 0.14, 0.15)], "west": [Color(0.78, 0.5, 0.34), Color(0.5, 0.28, 0.18)],
	"pirate": [Color(0.66, 0.6, 0.5), Color(0.38, 0.33, 0.28)], "desert": [Color(0.86, 0.66, 0.42), Color(0.58, 0.4, 0.24)],
	"alien": [Color(0.56, 0.44, 0.68), Color(0.26, 0.2, 0.36)]}


## The blended ground's material in the art style now (its tiles from the style's atlas): made so, and again when the
## style changes (WorldMap: the terrain's surfaces and the shores).
static func restyle_terrain_material(mat: ShaderMaterial) -> void:
	var rects: Array[Vector4] = []
	for tile: String in mat.get_meta(&"tiles", []):
		var r := uv_rect(tile)
		rects.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	mat.set_shader_parameter("rects", rects)
	var tex: Texture2D = load(Art.map_path())
	mat.set_shader_parameter("atlas_px", tex)
	mat.set_shader_parameter("atlas_ink", tex)
	mat.set_shader_parameter("ink", Art.ink_on())
	mat.set_shader_parameter("tile_px", float(Art.atlas().map.px))


static func is_terrain_material(mat: Material) -> bool:
	return mat is ShaderMaterial and mat.has_meta(&"tiles")


static func terrain_material(m: MapData, layers: Dictionary) -> ShaderMaterial:
	if _terrain_shader == null:
		_terrain_shader = load("res://shaders/terrain.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = _terrain_shader
	var tiles: Array[String] = []
	var by_layer := {}
	for g: String in layers:
		by_layer[int(layers[g])] = g
	var main_tile: String = TOP.get(by_layer.get(0, "g"), "grass_top")
	for i in 7:
		var tile: String = main_tile
		if by_layer.has(i):
			tile = TOP.get(by_layer[i], main_tile)
		if i == 5:
			tile = "rock_top" if not by_layer.has(5) or by_layer[5] == "r" else TOP.get(by_layer[5], "rock_top")
		tiles.append(tile)
	mat.set_meta(&"tiles", tiles)
	restyle_terrain_material(mat)
	mat.set_shader_parameter("cell", CELL)
	mat.set_shader_parameter("cap_from", float((m.extra.get("blend") as Dictionary).get("cap", 1000.0)))
	var rock_cols: Array = ROCK_COLOURS.get(m.theme, ROCK_COLOURS["meadow"])
	mat.set_shader_parameter("rock_light", rock_cols[0])
	mat.set_shader_parameter("rock_dark", rock_cols[1])
	var field := blend_field(m, layers)
	mat.set_shader_parameter("field_a", field[0])
	mat.set_shader_parameter("field_b", field[1])
	mat.set_shader_parameter("field_cells", Vector2(m.width + 2, m.depth + 2))
	mat.set_shader_parameter("use_field", true)
	return mat


## The blended grounds' layers as two smooth textures over the whole island (layers 1-4, then 5-6), so where two
## grounds meet is a curve that wanders, not the 45-degree saw-teeth that weights at the grid's corners make
## across its triangles. Each cell is its layer (sea and other grounds take their neighbours', so a coast isn't
## thinned), a cell a texel with a cell round the edge, then scaled up FIELD_RES times smoothly (cubic), and drawn
## filtered. The vertex weights stay as they were (the shader's use_field off: those). Presentation only.
const FIELD_RES := 4


static func blend_field(m: MapData, layers: Dictionary) -> Array[ImageTexture]:
	var out: Array[ImageTexture] = []
	for bytes: PackedByteArray in (m.ready_made.field if m.ready_made.has("field") else blend_bytes(m, layers)):
		var img := Image.create_from_data(m.width + 2, m.depth + 2, false, Image.FORMAT_RGBA8, bytes)
		img.resize((m.width + 2) * FIELD_RES, (m.depth + 2) * FIELD_RES, Image.INTERPOLATE_CUBIC)
		out.append(ImageTexture.create_from_image(img))
	return out


## blend_field's two pictures a texel a cell, before they're scaled up.
static func blend_bytes(m: MapData, layers: Dictionary) -> Array:
	if layers.is_empty():
		return []
	var w := m.width + 2
	var d := m.depth + 2
	var lay := PackedInt32Array()
	lay.resize(w * d)
	lay.fill(-1)
	for z in m.depth:
		for x in m.width:
			var g := m.ground_at(x, z)
			if layers.has(g):
				lay[(z + 1) * w + x + 1] = int(layers[g])
	var vals := PackedFloat32Array()
	vals.resize(w * d * 7)
	for i in w * d:
		if lay[i] >= 0:
			vals[i * 7 + lay[i]] = 1.0
	var has_coast := 4 in layers.values()
	for i in w * d:  # (not a layer of its own: its neighbours', so the edge of the land keeps its ground)
		if lay[i] >= 0:
			continue
		var x := i % w
		var z := i / w
		if m.is_pool(x - 1, z - 1):  # (a lake: its whole bowl is rock, as its steep banks are - never the coast's sand, which showed white in its corners)
			vals[i * 7 + 5] = 1.0
			continue
		var n := 0
		for oz in range(maxi(z - 1, 0), mini(z + 2, d)):
			for ox in range(maxi(x - 1, 0), mini(x + 2, w)):
				var j := oz * w + ox
				if lay[j] >= 0:
					vals[i * 7 + lay[j]] += 1.0
					n += 1
		if n > 0:
			for k in 7:
				vals[i * 7 + k] /= n
		if has_coast:  # (the shore's skirt out over it: half its neighbours', half the coast; past them, all coast)
			for k in 7:
				vals[i * 7 + k] *= 0.5 if n > 0 else 0.0
			vals[i * 7 + 4] += 0.5 if n > 0 else 1.0
	var a := PackedByteArray()
	var b := PackedByteArray()
	a.resize(w * d * 4)
	b.resize(w * d * 4)
	for i in w * d:
		for k in 4:
			a[i * 4 + k] = int(clampf(vals[i * 7 + 1 + k], 0.0, 1.0) * 255.0)
		b[i * 4] = int(clampf(vals[i * 7 + 5], 0.0, 1.0) * 255.0)
		b[i * 4 + 1] = int(clampf(vals[i * 7 + 6], 0.0, 1.0) * 255.0)
	return [a, b]


## Relief: each top corner's normal, the average of the tops that meet there at that height (a step's two
## sides don't blend), so the hills shade smoothly. Keyed by _vkey.
static func _smooth_normals(m: MapData, rect := Rect2i()) -> Dictionary:
	var sums := {}
	var area := rect.intersection(Rect2i(0, 0, m.width, m.depth)) if rect.has_area() else Rect2i(0, 0, m.width, m.depth)
	for z in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var g := m.ground_at(x, z)
			if g == "." or g == MapData.CRUMBLE:
				continue
			var k := m.corners(x, z)
			var pts: Array[Vector3] = [Vector3(x * CELL, k[0] * STEP, z * CELL), Vector3((x + 1) * CELL, k[1] * STEP, z * CELL),
				Vector3((x + 1) * CELL, k[2] * STEP, (z + 1) * CELL), Vector3(x * CELL, k[3] * STEP, (z + 1) * CELL)]
			var n := ((pts[3] - pts[0]).cross(pts[1] - pts[0])).normalized()
			if n.y < 0.0:
				n = -n
			for p in pts:
				var key := _vkey(p)
				sums[key] = sums.get(key, Vector3.ZERO) + n
	for key in sums:
		sums[key] = (sums[key] as Vector3).normalized()
	return sums


static func _vkey(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 4.0), roundi(p.y * 100.0), roundi(p.z * 4.0))


## As quad(), with a normal at each corner (smooth shading).
static func quad_n(st: SurfaceTool, pts: Array[Vector3], ns: Array[Vector3], tile: String, turn := 0) -> void:
	var r := uv_rect(tile)
	var uvs: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(ns[i])
		st.set_uv(uvs[(turn + i) % 4])
		st.add_vertex(pts[i])


## A crumble cell's slab: a step-thick block at the cell's height in the crumble texture, solid on its own body
## so it can fall away and come back (MapGrounds). {cell, node, body, top}.
const CRUMBLE_THICK := 0.5


static func crumble_slab(parent: Node3D, m: MapData, c: Vector2i, collide: bool) -> Dictionary:
	var top := m.level_at(c.x, c.y) * STEP
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inset := 0.04  # (a hair apart from its neighbours: the cracks between slabs show)
	box(st, Vector3(inset, -CRUMBLE_THICK, inset), Vector3(CELL - inset, 0.0, CELL - inset), TOP[MapData.CRUMBLE], SIDE[MapData.CRUMBLE], true)
	var holder := Node3D.new()
	holder.name = "Crumble_%d_%d" % [c.x, c.y]
	holder.position = Vector3(c.x * CELL, top, c.y * CELL)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = atlas_material()
	holder.add_child(mi)
	var body: StaticBody3D = null
	if collide:
		body = StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(CELL, CRUMBLE_THICK, CELL)
		cs.shape = shape
		cs.position = Vector3(CELL * 0.5, -CRUMBLE_THICK * 0.5, CELL * 0.5)
		body.add_child(cs)
		holder.add_child(body)
	parent.add_child(holder)
	return {"cell": c, "node": holder, "mesh": mi, "body": body, "top": top}


static func water(m: MapData) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	var sea_more := 1500.0 if m.has_relief() else 80.0  # (an open island: the sea reaches its neighbours)
	pm.size = Vector2(m.width * CELL + sea_more, m.depth * CELL + sea_more)
	pm.subdivide_width = 40
	pm.subdivide_depth = 30
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = Vector3(m.width * CELL * 0.5, m.sea_y(), m.depth * CELL * 0.5)
	if m.theme != "castle":  # (the castle's sea is lava: it keeps its own look below)
		mi.material_override = sea_material(m)
		return mi
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D tex : filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(0.25, 0.55, 0.9, 1.0);
uniform float tint_mix = 0.35;
uniform vec2 tiles = vec2(40.0, 30.0);
uniform float see_through = 0.0;  // (how much of what's under it shows: legs wading, the sea floor)
void vertex() {
	VERTEX.y += sin(VERTEX.x * 0.6 + TIME * 1.4) * 0.05 + cos(VERTEX.z * 0.5 + TIME * 1.1) * 0.05;
}
void fragment() {
	vec2 uv = UV * tiles + vec2(TIME * 0.02, TIME * 0.015);
	vec3 c = texture(tex, uv).rgb;
	ALBEDO = mix(c, tint.rgb, tint_mix);
	ROUGHNESS = 0.4;
	if (see_through > 0.0) {
		ALPHA = 1.0 - see_through;
	}
	if (!FRONT_FACING) {  // seen from under the water (MapUnderwater): a bright, rippling ceiling of light
		vec2 w = UV * tiles * 0.35;
		float a = sin(w.x * 2.3 + sin(w.y * 1.9 + TIME * 1.2) * 1.6 + TIME * 0.9);
		float b = sin(w.y * 2.1 + sin(w.x * 1.7 - TIME * 1.0) * 1.6 - TIME * 0.7);
		float ridge = pow(clamp(1.0 - abs(a + b) * 0.5, 0.0, 1.0), 5.0);
		vec3 lit = mix(tint.rgb * 1.25 + 0.12, vec3(0.85, 1.0, 1.0), 0.25 + ridge * 0.55);
		ALBEDO = mix(c, lit, 0.8);
		EMISSION = lit * (0.45 + ridge * 0.6);
		if (see_through > 0.0) {
			ALPHA = clamp(0.62 + ridge * 0.3, 0.0, 1.0);
		}
	}
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var img: Image = (load(Art.map_path()) as Texture2D).get_image()
	var r := uv_rect("water")
	var px := Rect2i(int(r.position.x * img.get_width()) + 1, int(r.position.y * img.get_height()) + 1,
		int(r.size.x * img.get_width()) - 2, int(r.size.y * img.get_height()) - 2)
	mat.set_shader_parameter("tex", ImageTexture.create_from_image(img.get_region(px)))
	mat.set_shader_parameter("tiles", Vector2(40.0, 30.0) * pm.size / Vector2(m.width * CELL + 80.0, m.depth * CELL + 80.0))
	mat.set_shader_parameter("tint", water_tint(m.theme))
	mat.set_shader_parameter("tint_mix", 0.75 if m.theme == "haunt" else (0.6 if m.theme == "alien" else 0.35))
	# see-through, so whoever's wading or swimming shows under the surface (not a lava sea: the castle's)
	mat.set_shader_parameter("see_through", {"castle": 0.0, "haunt": 0.18, "alien": 0.2}.get(m.theme, 0.3))
	mi.material_override = mat
	return mi


## The sea's waves, shared by the open sea and the pools (a look only: swimming reads the flat surface).
## Rolling swells and smaller chop, summed per pixel into the surface's slope: the sun glints off it, the
## sky shows in it at a low angle (fresnel), it's clearer and lighter in the shallows by the shore, and
## foam laps along the shore line (`land`: a soft mask of the land, from shore_mask).
const WAVES_GLSL := """
vec2 wave_slope(vec2 p, float t) {
	vec2 g = vec2(0.0);
	// (direction, length, height, speed) - long swells first, then the chop
	vec4 w[7] = vec4[7](
		vec4(0.94, 0.34, 11.0, 0.10), vec4(0.62, -0.78, 7.3, 0.07), vec4(-0.45, 0.89, 4.9, 0.05),
		vec4(0.99, -0.14, 2.6, 0.03), vec4(-0.8, -0.6, 1.7, 0.022), vec4(0.3, 0.95, 1.1, 0.016),
		vec4(-0.97, 0.24, 0.7, 0.011));
	for (int i = 0; i < 7; i++) {
		vec2 d = normalize(w[i].xy);
		float k = 6.2831 / w[i].z;
		float ph = dot(d, p) * k + t * sqrt(9.8 * k) * 0.55 + float(i) * 1.7;
		g += d * (w[i].w * k * cos(ph));
	}
	return g;
}
"""

## How deep the water is (straight down, world units) over whatever's drawn under it at this pixel, from the depth
## buffer: the water clears in the shallows and turns solid with depth, so nothing deep shows through (the shelf's
## edge, the floor of a pool). Both renderers' depth conventions.
const DEPTH_GLSL := """
uniform sampler2D under_depth : hint_depth_texture, filter_nearest, repeat_disable;
float water_depth(vec2 suv, float d_here, mat4 inv_proj, vec3 view, mat4 inv_view) {
	float d = texture(under_depth, suv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = inv_proj * vec4(vec3(suv, d) * 2.0 - 1.0, 1.0);
#else
	vec4 v = inv_proj * vec4(suv * 2.0 - 1.0, d, 1.0);
#endif
	float behind = -v.z / v.w - d_here;  // (along the view, past the surface)
	float down = abs((inv_view * vec4(view, 0.0)).y);
	return max(behind, 0.0) * max(down, 0.15);
}
"""

const SEA_SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec4 tint : source_color = vec4(0.25, 0.55, 0.9, 1.0);
uniform vec4 deep_col : source_color = vec4(0.04, 0.2, 0.42, 1.0);
uniform vec4 shallow_col : source_color = vec4(0.3, 0.85, 0.85, 1.0);
uniform vec4 sky_col : source_color = vec4(0.75, 0.9, 1.0, 1.0);
uniform vec4 foam_col : source_color = vec4(0.95, 0.98, 1.0, 1.0);
uniform sampler2D land : filter_linear, repeat_disable;
uniform vec2 land_origin = vec2(0.0);
uniform vec2 land_size = vec2(1.0);
uniform float see_through = 0.0;  // (how much of what's under it shows: legs wading, the sea floor)
uniform float shore_on = 1.0;
uniform float clear_to = 2.2;  // (how deep the water is still a little clear)
varying vec3 wpos;
//WAVES
//DEPTH
void vertex() {
	VERTEX.y += sin(VERTEX.x * 0.6 + TIME * 1.4) * 0.05 + cos(VERTEX.z * 0.5 + TIME * 1.1) * 0.05;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float shore_at(vec2 p) {
	vec2 uv = (p - land_origin) / land_size;
	float o = 1.2 / max(land_size.x, 1.0);
	float s = texture(land, uv).r * 0.4;
	s += texture(land, uv + vec2(o, 0.0)).r * 0.15 + texture(land, uv - vec2(o, 0.0)).r * 0.15;
	s += texture(land, uv + vec2(0.0, o)).r * 0.15 + texture(land, uv - vec2(0.0, o)).r * 0.15;
	return s * shore_on;
}
void fragment() {
	if (texture(land, (wpos.xz - land_origin) / land_size).g > 0.5) discard;  // (a pond's own deep bowl, not the sea)
	float t = TIME;
	vec2 g = wave_slope(wpos.xz, t);
	float shore = shore_at(wpos.xz);
	g *= 1.0 - shore * 0.5;  // (calmer in the shallows)
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	if (FRONT_FACING) {
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		vec3 body = mix(deep_col.rgb, tint.rgb, 0.55 + 0.25 * clamp(g.x * 2.0 + 0.5, 0.0, 1.0));
		body = mix(body, shallow_col.rgb, smoothstep(0.05, 0.55, shore) * 0.7);
		vec3 c = mix(body, sky_col.rgb, clamp(fres * 0.75, 0.0, 0.75));
		// foam: lapping bands along the shore, and a little on the steepest chop out at sea
		float band = sin(shore * 22.0 - t * 2.2 + sin(wpos.x * 0.7 + wpos.z * 0.5) * 1.5);
		float lap = smoothstep(0.18, 0.4, shore) * smoothstep(0.75, 0.3, band) * (1.0 - smoothstep(0.62, 0.8, shore));
		lap += smoothstep(0.55, 0.7, shore) * 0.85;
		float crest = smoothstep(0.42, 0.62, length(g)) * 0.35;
		float foam = clamp(lap + crest, 0.0, 1.0);
		c = mix(c, foam_col.rgb, foam);
		ALBEDO = c;
		ROUGHNESS = mix(0.06, 0.5, foam);
		SPECULAR = 0.65;
		EMISSION = c * 0.06;
		float deep = smoothstep(0.15, clear_to, water_depth(SCREEN_UV, -VERTEX.z, INV_PROJECTION_MATRIX, VIEW, INV_VIEW_MATRIX));
		ALPHA = clamp(mix(1.0 - see_through * (1.0 - shore * 0.6) * (1.0 - deep), 1.0, max(fres, foam)), 0.0, 1.0);
	} else {  // seen from under the water (MapUnderwater): a bright, rippling ceiling of light
		vec2 w = wpos.xz * 0.35;
		float a = sin(w.x * 2.3 + sin(w.y * 1.9 + t * 1.2) * 1.6 + t * 0.9);
		float b = sin(w.y * 2.1 + sin(w.x * 1.7 - t * 1.0) * 1.6 - t * 0.7);
		float ridge = pow(clamp(1.0 - abs(a + b) * 0.5, 0.0, 1.0), 5.0);
		vec3 lit = mix(tint.rgb * 1.25 + 0.12, vec3(0.85, 1.0, 1.0), 0.25 + ridge * 0.55);
		ALBEDO = lit;
		EMISSION = lit * (0.45 + ridge * 0.6);
		ALPHA = see_through > 0.0 ? clamp(0.62 + ridge * 0.3, 0.0, 1.0) : 1.0;
	}
}
"""

static var _sea_shader: Shader
const DEPTH_CALL := "water_depth(SCREEN_UV, -VERTEX.z, INV_PROJECTION_MATRIX, VIEW, INV_VIEW_MATRIX)"


## A water shader put together. Reading the depth buffer means the graphics chip stops halfway through the picture,
## puts it all away and copies the whole screen's depth - on a phone, a good part of the frame. There the depth is
## looked up instead, in a picture of how deep the water is everywhere (_give_bed), plus `more`. (A swimmer's legs then don't show
## through it: only the banks and floors do.)
static func _water_code(code: String, more := "0.0") -> String:
	code = code.replace("//WAVES", WAVES_GLSL)
	if Session.phone_web():
		return code.replace("//DEPTH", BED_GLSL).replace(DEPTH_CALL, "bed_at(wpos.xz) + " + more)
	return code.replace("//DEPTH", DEPTH_GLSL)


const BED_GLSL := """
uniform sampler2D bed : filter_linear, repeat_disable, hint_default_white;
uniform vec2 bed_size = vec2(1.0);
float bed_at(vec2 p) {
	return texture(bed, (p / bed_size * (vec2(textureSize(bed, 0)) - 1.0) + 0.5) / vec2(textureSize(bed, 0))).r * 2.55;
}
"""


## A phone's water: `mat` told how deep it is over the banks and floors (MapShores' own heights, SUB points a cell;
## 2.55 units and deeper: white). Nothing to do elsewhere: the depth buffer says.
static func _give_bed(mat: ShaderMaterial, m: MapData) -> void:
	if not Session.phone_web():
		return
	var n := MapShores.SUB
	var w := m.width * n + 1
	var d := m.depth * n + 1
	var bytes := PackedByteArray()
	bytes.resize(w * d)
	bytes.fill(255)
	var banks := MapShores.banks(m)
	var sea := m.sea_y()
	for c: Vector2i in banks:
		if c.x < 0 or c.y < 0 or c.x >= m.width or c.y >= m.depth:
			continue
		var hs: PackedFloat32Array = PackedFloat32Array(banks[c][0])
		var top := m.pool_surface(c) if m.is_pool(c.x, c.y) else sea
		for j in n + 1:
			var row := (c.y * n + j) * w + c.x * n
			for i in n + 1:
				bytes[row + i] = clampi(int((top - hs[j * (n + 1) + i]) * 100.0), 0, 255)
	mat.set_shader_parameter("bed", ImageTexture.create_from_image(Image.create_from_data(w, d, false, Image.FORMAT_R8, bytes)))
	mat.set_shader_parameter("bed_size", Vector2(m.width, m.depth) * CELL)


static func sea_material(m: MapData) -> ShaderMaterial:
	if _sea_shader == null:
		_sea_shader = Shader.new()
		_sea_shader.code = _water_code(SEA_SHADER, "2.2 * (1.0 - smoothstep(0.02, 0.3, shore))")  # (deeper out from the shore: the banks' heights stop a cell out)
	var mat := ShaderMaterial.new()
	mat.shader = _sea_shader
	var t := water_tint(m.theme)
	mat.set_shader_parameter("tint", t)
	mat.set_shader_parameter("deep_col", t.lerp(Color(0.02, 0.12, 0.3), 0.55).darkened(0.25))
	mat.set_shader_parameter("shallow_col", t.lerp(Color(0.35, 0.95, 0.88), 0.55).lightened(0.15))
	mat.set_shader_parameter("sky_col", t.lerp(Color(0.85, 0.95, 1.0), 0.7))
	mat.set_shader_parameter("foam_col", t.lerp(Color(0.97, 0.99, 1.0), 0.88))
	mat.set_shader_parameter("see_through", {"haunt": 0.18, "alien": 0.2}.get(m.theme, 0.3))
	var mask := shore_mask(m)
	mat.set_shader_parameter("land", mask[0])
	mat.set_shader_parameter("land_origin", mask[1])
	mat.set_shader_parameter("land_size", mask[2])
	_give_bed(mat, m)
	return mat


const SHORE_PAD := 3  # empty cells round the mask's edge (the sea past the map reads as open water)
const SHORE_RES := 4  # mask pixels per cell


## The land as a soft mask for the water's shallows and shore foam (red), and the ponds (green: the sea isn't drawn
## there, where a pond's bowl goes deeper than the sea): [texture, world x/z origin, world size].
static func shore_mask(m: MapData) -> Array:
	var w := m.width + SHORE_PAD * 2
	var d := m.depth + SHORE_PAD * 2
	var a := PackedFloat32Array()
	a.resize(w * d)
	var ponds := PackedByteArray()
	ponds.resize(w * d)
	for z in m.depth:
		for x in m.width:
			if m.has_ground(x, z) and not m.is_pool(x, z):
				a[(z + SHORE_PAD) * w + x + SHORE_PAD] = 1.0
			elif m.is_pool(x, z):
				ponds[(z + SHORE_PAD) * w + x + SHORE_PAD] = 255
	for _pass in 2:  # (softened: the shallows reach a couple of cells out)
		var b := PackedFloat32Array()
		b.resize(w * d)
		for z in range(1, d - 1):
			for x in range(1, w - 1):
				var i := z * w + x
				b[i] = (a[i] * 2.0 + a[i - 1] + a[i + 1] + a[i - w] + a[i + w]) / 6.0
		a = b
	var bytes := PackedByteArray()
	bytes.resize(w * d * 2)
	for i in w * d:
		bytes[i * 2] = int(clampf(a[i], 0.0, 1.0) * 255.0)
		bytes[i * 2 + 1] = ponds[i]
	var img := Image.create_from_data(w, d, false, Image.FORMAT_RG8, bytes)
	img.resize(w * SHORE_RES, d * SHORE_RES, Image.INTERPOLATE_BILINEAR)
	var origin := Vector2(-SHORE_PAD * CELL, -SHORE_PAD * CELL)
	return [ImageTexture.create_from_image(img), origin, Vector2(w * CELL, d * CELL)]


## The Pools' water: a see-through rippling surface over each pool cell, a little under its rim, and the
## water's sides down to the floor where a pool meets lower ground or another pool's edge (null: no pools).
static func pool_water(m: MapData) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for z in m.depth:
		for x in m.width:
			if not m.is_pool(x, z):
				continue
			any = true
			var y := m.pool_surface(Vector2i(x, z))
			var x0 := x * CELL
			var z0 := z * CELL
			for v in [Vector3(x0, y, z0), Vector3(x0 + CELL, y, z0), Vector3(x0 + CELL, y, z0 + CELL),
					Vector3(x0, y, z0), Vector3(x0 + CELL, y, z0 + CELL), Vector3(x0, y, z0 + CELL)]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v.x, v.z) / CELL)
				st.add_vertex(v)
	if not any:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "PoolWater"
	mi.mesh = st.commit()
	var sh := Shader.new()
	sh.code = _water_code("""
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.25, 0.6, 0.95, 1.0);
varying vec3 wpos;
//WAVES
//DEPTH
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 g = wave_slope(wpos.xz * 1.6, TIME * 1.2) * 0.45;  // (smaller, calmer waves than the sea's)
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	if (FRONT_FACING) {
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float deep = FRONT_FACING ? smoothstep(0.1, 2.4, water_depth(SCREEN_UV, -VERTEX.z, INV_PROJECTION_MATRIX, VIEW, INV_VIEW_MATRIX)) : 0.0;
	ALBEDO = mix(tint.rgb * (0.88 + 0.25 * g.x) * (1.0 - 0.3 * deep), vec3(0.85, 0.95, 1.0), fres * 0.6);
	ALPHA = mix(mix(0.5, 0.97, deep), 1.0, fres * 0.4);
	ROUGHNESS = 0.08;
	SPECULAR = 0.65;
}
""")
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tint", water_tint(m.theme).lightened(0.15))
	_give_bed(mat, m)
	mi.material_override = mat
	return mi


## The pools' corners rounded off (a look only: walking and swimming keep the cells' square edges): in each of a
## pool cell's corners where land wraps round it (the land on both sides of the corner), a quarter-round of
## that land's ground fills the square corner over the water, with its bank down to the pool's floor - so a
## pool's edge, and a staircase of them on a diagonal, reads as a rounded shore instead of a grid.
const SHORE_R := 0.55  # the round's radius, in cells
const SHORE_SEGS := 6


static func pool_shore(m: MapData) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var corner_dirs: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]  # NW NE SE SW
	for z in m.depth:
		for x in m.width:
			if not m.is_pool(x, z):
				continue
			var floor_y := float(m.floor_height(x, z)) * STEP
			for ci in 4:
				var d := corner_dirs[ci]
				var side_a := Vector2i(x + d.x, z)  # (the land beside the corner, each way)
				var side_b := Vector2i(x, z + d.y)
				if not (m.has_land(side_a.x, side_a.y) and m.has_land(side_b.x, side_b.y)):
					continue
				var kc := m.corners(side_a.x, side_a.y)  # the rim's height at the corner: the land's own corner there
				var rim_i: int = [1, 0, 3, 2][ci]  # (that corner, counted from the land cell: NE, NW, SW, SE)
				var top_y := kc[rim_i] * STEP
				if top_y <= floor_y + 0.01:
					continue
				any = true
				var g := m.ground_at(side_a.x, side_a.y)
				var tile: String = TOP.get(g, "grass_top")
				var wall_tile: String = SIDE_PLAIN.get(g, SIDE.get(g, "dirt_side"))
				var c := Vector2((x + (1 if d.x > 0 else 0)) * CELL, (z + (1 if d.y > 0 else 0)) * CELL)  # the corner
				var r := SHORE_R * CELL
				var centre := c - Vector2(d) * r  # (the round's centre, inside the pool)
				var arc: Array[Vector2] = []
				for k in SHORE_SEGS + 1:  # from the side along x to the side along z
					var ang := PI * 0.5 * float(k) / SHORE_SEGS
					arc.append(centre + Vector2(d.x * cos(ang), 0.0) * r + Vector2(0.0, d.y * sin(ang)) * r)
				var ur := uv_rect(tile)
				for k in SHORE_SEGS:  # the top: a fan from the corner to the arc
					for v: Vector2 in [c, arc[k], arc[k + 1]]:
						var f := Vector2(fposmod(v.x / CELL, 1.0), fposmod(v.y / CELL, 1.0))
						st.set_normal(Vector3.UP)
						st.set_uv(ur.position + f * ur.size)
						st.add_vertex(Vector3(v.x, top_y + 0.01, v.y))
				var wr := uv_rect(wall_tile)
				var drop := top_y - floor_y
				var vfrac := clampf(drop / CELL, 0.1, 1.0)
				for k in SHORE_SEGS:  # the bank: the arc's face down to the floor
					var p0 := arc[k]
					var p1 := arc[k + 1]
					var n0 := (centre - p0).normalized()
					var n1 := (centre - p1).normalized()
					var u0 := float(k) / SHORE_SEGS
					var u1 := float(k + 1) / SHORE_SEGS
					var quad_pts := [[Vector3(p0.x, top_y, p0.y), n0, Vector2(u0, 0.0)], [Vector3(p1.x, top_y, p1.y), n1, Vector2(u1, 0.0)],
						[Vector3(p1.x, floor_y, p1.y), n1, Vector2(u1, vfrac)], [Vector3(p0.x, floor_y, p0.y), n0, Vector2(u0, vfrac)]]
					for i in [0, 1, 2, 0, 2, 3]:
						st.set_normal(Vector3(quad_pts[i][1].x, 0.0, quad_pts[i][1].y))
						st.set_uv(wr.position + quad_pts[i][2] * wr.size)
						st.add_vertex(quad_pts[i][0])
	if not any:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "PoolShore"
	mi.mesh = st.commit()
	mi.material_override = atlas_material()
	return mi


static func water_tint(theme: String) -> Color:
	match theme:
		"snow": return Color(0.55, 0.8, 0.95)
		"haunt": return Color(0.3, 0.2, 0.45)
		"castle": return Color(1.0, 0.45, 0.1)
		"pirate": return Color(0.15, 0.7, 0.85)
		"desert": return Color(0.2, 0.75, 0.8)
		"west": return Color(0.45, 0.6, 0.75)
		"alien": return Color(0.2, 0.5, 0.18)
	return Color(0.25, 0.55, 0.9)


# ============================================================================
# Level entrances (EntranceModels)
# ============================================================================

## Whether a level has a side-on tile map (a 2D level), not just a 3D course.
static func has_tiles(level_path: String) -> bool:
	var d = Content.json(level_path)
	return d is Dictionary and not (d.get("tiles", []) as Array).is_empty()


# ============================================================================
# Props (static ones go into one atlas mesh)
# ============================================================================

static func pedestal(st: SurfaceTool, at: Vector3, size := 1.8, height := 0.35) -> void:
	box(st, at + Vector3(-size * 0.5, 0.0, -size * 0.5), at + Vector3(size * 0.5, height, size * 0.5), "stone_top", "stone_side")


## A shop: a sprout's own little travelling stall, set up wherever it's stopped. A plank floor; an X-braced counter
## at the front; behind it the sprout keeper with shelves either side stocked with what they sell (power-ups, hats,
## pets, trails); a lattice back wall with its wings; crates, a sack and a lantern round it, bunting under the roof;
## and on top a canopy wearing the ? box's eye, fading round the rainbow in step with the boxes (Rainbow). Built
## round its own foot, facing +z, about a house's size.
const STALL_SCALE := 0.85  # (its size against a house's, as a node grows it)
const STALL_WOOD := Color(0.62, 0.43, 0.25)
const STALL_DARK := Color(0.4, 0.26, 0.15)
const STALL_PLANK := Color(0.74, 0.56, 0.34)
## What a stall may have on its shelves (each stall picks its own: shop_stall's seed).
const STALL_WARES := {"powers": ["jump", "speed", "triple_jump", "wings", "bow", "hammer", "fire_flower", "lasso", "spurs",
	"cutlass", "parrot", "moon_boots", "bubbles", "claws", "jetpack", "magnet", "star", "1up", "ankh", "sun_disc"]}


## The stall's solid parts, [low corner, high corner] as built (its front +z): the body from the back wall to the
## counter's front, roof high (you stand on its roof, never inside), the roof's overhang, the wings, the crates.
const STALL_SOLIDS := [
	[Vector3(-1.07, 0.0, -0.7), Vector3(1.07, 2.05, 0.74)],
	[Vector3(-1.25, 1.82, -0.97), Vector3(1.25, 2.1, 0.95)],
	[Vector3(-1.5, 0.0, -0.72), Vector3(-1.0, 1.45, -0.24)],
	[Vector3(1.0, 0.0, -0.72), Vector3(1.5, 1.45, -0.24)],
	[Vector3(-1.56, 0.0, 0.26), Vector3(-1.08, 0.4, 0.74)],
	[Vector3(1.08, 0.0, 0.26), Vector3(1.56, 0.74, 0.74)],
]


## One of the stall's solid boxes, turned `turns` quarter turns with it and grown by `sk`.
static func stall_collider(solids: StaticBody3D, top: Vector3, sk: float, turns: int, lo: Vector3, hi: Vector3) -> void:
	var a := _quarter(lo, turns)
	var b := _quarter(hi, turns)
	var mn := Vector3(minf(a.x, b.x), lo.y, minf(a.z, b.z))
	var mx := Vector3(maxf(a.x, b.x), hi.y, maxf(a.z, b.z))
	box_collider(solids, top + (mn + mx) * 0.5 * sk, (mx - mn) * sk)


## `v` turned about y by `turns` quarter turns (as Node3D.rotation.y = turns * PI / 2 turns it: +z to +x).
static func _quarter(v: Vector3, turns: int) -> Vector3:
	match posmod(turns, 4):
		1:
			return Vector3(v.z, v.y, -v.x)
		2:
			return Vector3(-v.x, v.y, -v.z)
		3:
			return Vector3(-v.z, v.y, v.x)
	return v


## Which way a stall at cell `c` opens (quarter turns from +z): toward the most walkable land at its own level in
## front of it, wide enough to walk up to - never out over the sea. Ties keep the first (+z, +x, -z, -x).
static func stall_facing(m: MapData, c: Vector2i, sk: float) -> int:
	var here := m.level_at(c.x, c.y)
	var mid := (Vector2(c) + Vector2(0.5, 0.5)) * CELL
	var best := 0
	var best_score := -1.0
	for q in 4:
		var f3 := _quarter(Vector3(0, 0, 1), q)
		var f := Vector2(f3.x, f3.z)
		var side := Vector2(f.y, -f.x)
		var score := 0.0
		for i in 6:
			var ahead := sk * (0.9 + 0.55 * i)
			var weight := 1.0 if i < 3 else 0.5
			for k: float in [-0.8, 0.0, 0.8]:
				var at := mid + f * ahead + side * k * sk
				var cx := floori(at.x / CELL)
				var cz := floori(at.y / CELL)
				if m.has_land(cx, cz) and absf(m.level_at(cx, cz) - here) <= 1.5:
					score += weight
		if score > best_score + 0.001:
			best_score = score
			best = q
	return best


static func shop_stall(parent: Node3D, _theme := "", look_seed := 0) -> void:
	var rng := RandomNumberGenerator.new()  # (presentation only: each stall's keeper and wares, the same every time)
	rng.seed = look_seed
	var powers: Array = (STALL_WARES.powers as Array).duplicate()
	for i in range(powers.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = powers[i]
		powers[i] = powers[j]
		powers[j] = t
	var wares := {"powers": powers.slice(0, 6), "hats": [], "pets": [], "jars": []}
	for k in 3:
		wares.hats.append(rng.randi_range(0, maxi(Hats.count() - 1, 0)))
		wares.jars.append(rng.randf())
	for k in 6:
		wares.pets.append(rng.randi_range(0, Followers.VARIANTS - 1))
	var keeper_v := 0 if look_seed == 0 else rng.randi_range(0, Followers.VARIANTS - 1)
	var w := 2.0   # (its width, and its depth's front and back)
	var front := 0.62
	var back := -0.64
	# the floor, its planks
	_part(parent, _slab(Vector3(w + 0.14, 0.08, 1.5)), Vector3(0, 0.04, 0), STALL_PLANK.darkened(0.08))
	for i in 7:
		_part(parent, _slab(Vector3(w + 0.1, 0.02, 0.012)), Vector3(0, 0.085, -0.7 + i * 0.22), STALL_DARK)
	# its four posts
	for px: float in [-w * 0.5 + 0.04, w * 0.5 - 0.04]:
		for pz: float in [front, back]:
			_part(parent, _slab(Vector3(0.1, 1.78, 0.1)), Vector3(px, 0.89 + 0.08, pz), STALL_DARK)
	# the back wall: a dark cloth behind a lattice of light slats (the drawing's grid)
	_part(parent, _slab(Vector3(w - 0.08, 1.5, 0.03)), Vector3(0, 0.83, back - 0.02), Color(0.32, 0.2, 0.3))
	for i in 6:
		_part(parent, _slab(Vector3(w - 0.08, 0.035, 0.035)), Vector3(0, 0.18 + i * 0.28, back + 0.01), STALL_PLANK)
	for i in 9:
		_part(parent, _slab(Vector3(0.035, 1.5, 0.035)), Vector3(-w * 0.5 + 0.12 + i * (w - 0.24) / 8.0, 0.83, back + 0.01), STALL_PLANK)
	# its wings: lattice panels turned out from the back corners
	for side: float in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.position = Vector3(side * (w * 0.5 - 0.02), 0.08, back)
		wing.rotation.y = side * deg_to_rad(-38.0)
		parent.add_child(wing)
		var ww := 0.62
		_part(wing, _slab(Vector3(ww, 1.32, 0.03)), Vector3(side * ww * 0.5, 0.66, -0.01), Color(0.32, 0.2, 0.3))
		for i in 5:
			_part(wing, _slab(Vector3(ww, 0.035, 0.035)), Vector3(side * ww * 0.5, 0.1 + i * 0.29, 0.01), STALL_PLANK)
		for i in 4:
			_part(wing, _slab(Vector3(0.035, 1.32, 0.035)), Vector3(side * (0.04 + i * (ww - 0.06) / 3.0), 0.66, 0.01), STALL_PLANK)
		_part(wing, _slab(Vector3(0.07, 1.4, 0.07)), Vector3(side * ww, 0.7, 0), STALL_DARK)
	# the shelves either side of the keeper, and what's on them
	for side: float in [-1.0, 1.0]:
		var sx := side * 0.62
		_part(parent, _slab(Vector3(0.05, 1.3, 0.26)), Vector3(sx - 0.29, 0.73, back + 0.15), STALL_WOOD)
		_part(parent, _slab(Vector3(0.05, 1.3, 0.26)), Vector3(sx + 0.29, 0.73, back + 0.15), STALL_WOOD)
		for row in 3:
			var y := 0.42 + row * 0.4
			_part(parent, _slab(Vector3(0.62, 0.04, 0.28)), Vector3(sx, y, back + 0.15), STALL_WOOD.lightened(0.08))
			for k in 3:
				var at := Vector3(sx - 0.18 + k * 0.18, y + 0.13, back + 0.17)
				_stall_ware(parent, at, side, row, k, wares)
	# the keeper: a sprout, minding the shop from a stool (seen over the counter)
	var stool_h := 0.46
	_part(parent, _cyl(0.17, 0.17, 0.06, 10), Vector3(0, 0.08 + stool_h - 0.03, -0.18), STALL_PLANK)
	_part(parent, _cyl(0.15, 0.15, 0.02, 10), Vector3(0, 0.08 + stool_h - 0.07, -0.18), STALL_DARK)
	for leg in 3:
		var a := TAU * leg / 3.0 + 0.5
		_part(parent, _slab(Vector3(0.035, stool_h - 0.06, 0.035)), Vector3(cos(a) * 0.11, 0.08 + (stool_h - 0.06) * 0.5,
			-0.18 + sin(a) * 0.11), STALL_DARK)
	_stall_keeper(parent, Vector3(0, 0.08 + stool_h, -0.18), keeper_v)
	# the counter: its top, and a zigzag-braced front (the drawing's)
	var ch := 0.74
	_part(parent, _slab(Vector3(w - 0.02, 0.07, 0.34)), Vector3(0, ch + 0.08, front - 0.06), STALL_PLANK)
	_part(parent, _slab(Vector3(w - 0.1, ch, 0.04)), Vector3(0, ch * 0.5 + 0.08, front - 0.2), Color(0.5, 0.33, 0.2))
	for y: float in [0.12, ch + 0.02]:
		_part(parent, _slab(Vector3(w - 0.1, 0.06, 0.06)), Vector3(0, y, front - 0.16), STALL_DARK)
	for ex: float in [-w * 0.5 + 0.05, w * 0.5 - 0.05]:
		_part(parent, _slab(Vector3(0.07, ch - 0.06, 0.07)), Vector3(ex, 0.08 + ch * 0.5, front - 0.16), STALL_DARK)
	var bays := 8  # (each bay one slat, leaning alternate ways: a row of triangles)
	var bw := (w - 0.1) / bays
	var bh := ch - 0.14
	var diag := sqrt(bw * bw + bh * bh)
	var ang := atan2(bh, bw)
	for b in bays:
		var cx := -w * 0.5 + 0.05 + (b + 0.5) * bw
		_part(parent, _slab(Vector3(diag, 0.05, 0.04)), Vector3(cx, 0.08 + ch * 0.5, front - 0.14), STALL_WOOD,
			Vector3(0, 0, ang if b % 2 == 0 else -ang))
	# odds and ends: crates by it, a sack, a lantern on its post
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * (w * 0.5 + 0.32), 0.0, 0.5)
		_part(parent, _slab(Vector3(0.42, 0.38, 0.42)), at + Vector3(0, 0.19, 0), STALL_WOOD, Vector3(0, side * 0.3, 0))
		_part(parent, _slab(Vector3(0.44, 0.05, 0.08)), at + Vector3(0, 0.3, 0), STALL_DARK, Vector3(0, side * 0.3, 0))
		_part(parent, _slab(Vector3(0.44, 0.05, 0.08)), at + Vector3(0, 0.1, 0), STALL_DARK, Vector3(0, side * 0.3, 0))
	var sack := SphereMesh.new()
	sack.radius = 0.2
	sack.height = 0.34
	_part(parent, sack, Vector3(w * 0.5 + 0.3, 0.55, 0.48), Color(0.78, 0.66, 0.45))
	_part(parent, _slab(Vector3(0.04, 0.2, 0.04)), Vector3(-w * 0.5 + 0.04, 1.55, front + 0.1), STALL_DARK)
	var lamp := SphereMesh.new()
	lamp.radius = 0.07
	lamp.height = 0.16
	_part(parent, lamp, Vector3(-w * 0.5 + 0.04, 1.4, front + 0.1), Color(1.0, 0.8, 0.4), Vector3.ZERO, true)
	# bunting under the roof's front edge, the rainbow's colours
	var flags := 9
	for i in flags:
		var t := float(i) / float(flags - 1)
		var fx := lerpf(-w * 0.5 + 0.1, w * 0.5 - 0.1, t)
		var sag := 0.08 * (1.0 - pow(2.0 * t - 1.0, 2.0))
		var flag := PrismMesh.new()
		flag.size = Vector3(0.14, 0.16, 0.01)
		_part(parent, flag, Vector3(fx, 1.7 - sag, front + 0.07), Color.from_hsv(t * 0.85, 0.6, 0.95), Vector3(PI, 0, 0))
	# the roof: a canopy, its rims solid glow in the colour of the moment, its top the ? box's eye crate drawn
	# large (its cyan fading round the rainbow with the boxes)
	var mats := Rainbow.roof_materials()
	var roof := MeshInstance3D.new()
	roof.name = "Roof"
	var rm := BoxMesh.new()
	rm.size = Vector3(w + 0.5, 0.2, 1.9)
	roof.mesh = rm
	roof.material_override = mats[1]
	roof.position = Vector3(0, 1.94, -0.02)
	roof.rotation.x = deg_to_rad(7.0)  # (tipped toward you a touch: its eye seen walking up)
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(roof)
	var top := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w + 0.5, 1.9)
	top.mesh = qm
	top.material_override = mats[0]
	top.position = Vector3(0, 0.101, 0)
	top.rotation.x = -PI * 0.5  # (facing up)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof.add_child(top)
	_part(parent, _slab(Vector3(w + 0.56, 0.06, 0.06)), Vector3(0, 1.82, front + 0.33), STALL_DARK, Vector3(deg_to_rad(7.0), 0, 0))


## One thing on a shelf: power-ups and hats on the left, pets and trails on the right (`side`), facing out.
static func _stall_ware(parent: Node3D, at: Vector3, side: float, row: int, k: int, wares: Dictionary) -> void:
	var tex: Texture2D = null
	if side < 0.0:
		if row < 2:
			var powers: Array = wares.powers
			tex = Hud.sprite_icon("power_" + str(powers[(row * 3 + k) % powers.size()]))
		else:
			tex = Hats.texture(int(wares.hats[k]) % maxi(Hats.count(), 1))
	elif row == 1:  # (trails: little jars of coloured sparkle)
		var jar := CylinderMesh.new()
		jar.top_radius = 0.055
		jar.bottom_radius = 0.06
		jar.height = 0.16
		_part(parent, jar, at + Vector3(0, -0.04, 0), Color.from_hsv(float(wares.jars[k]), 0.7, 1.0), Vector3.ZERO, true)
		_part(parent, _slab(Vector3(0.1, 0.03, 0.1)), at + Vector3(0, 0.055, 0), STALL_DARK)
		return
	else:
		var pets: Array = wares.pets
		tex = Hud.sprite_icon("sprout_v%d" % int(pets[((row / 2) * 3 + k) % pets.size()]))
	if tex == null:
		return
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.pixel_size = 0.15 / maxf(tex.get_height(), 1.0)
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.position = at
	parent.add_child(sp)


## The shopkeeper: a pet (each stall its own: v), grown to a keeper's size, on a stool behind the counter.
const KEEPER_TALL := 0.72  # the stall's sprout, as tall as its picture


static func _stall_keeper(parent: Node3D, at: Vector3, v := 0) -> void:
	var keeper := PlaceModels.Keeper.new("pet_%d" % v, KEEPER_TALL, "band")
	keeper.position = at
	parent.add_child(keeper)


## The colour a path to `n` is painted (its compass pin's), grey while it's locked.
static func path_colour(n: Dictionary, open: bool) -> Color:
	if not open:
		return Color(0.6, 0.6, 0.63)
	var kind := str(n.get("type", ""))
	if kind == "pipe" and str(n.get("kind", "")) == "bridge":
		kind = "bridge"
	var look: Array = MapCompass.KINDS.get(kind, MapCompass.KINDS.level)
	return look[0]


# ============================================================================
# Grass tufts and wildflowers (the open islands)
# ============================================================================

## Per ground: tufts per cell, and their colours (a tuft takes one, a little lighter or darker).
const TUFTS := {
	"g": [5.0, [Color(0.36, 0.72, 0.22), Color(0.28, 0.6, 0.2), Color(0.5, 0.8, 0.26), Color(0.42, 0.66, 0.16)]],
	"f": [5.0, [Color(0.4, 0.76, 0.26), Color(0.32, 0.64, 0.22), Color(0.55, 0.82, 0.3)]],
	"a": [2.0, [Color(0.82, 0.52, 0.16), Color(0.7, 0.38, 0.12), Color(0.88, 0.7, 0.24)]],
	"h": [2.0, [Color(0.36, 0.3, 0.46), Color(0.28, 0.34, 0.3), Color(0.44, 0.36, 0.5)]],
	"m": [3.0, [Color(0.3, 0.42, 0.22), Color(0.36, 0.38, 0.18), Color(0.24, 0.36, 0.2)]],
	"z": [2.0, [Color(0.6, 0.3, 0.8), Color(0.3, 0.7, 0.8), Color(0.5, 0.36, 0.86)]],
	"s": [0.35, [Color(0.78, 0.72, 0.38), Color(0.62, 0.66, 0.3)]],
	"d": [0.45, [Color(0.74, 0.6, 0.3), Color(0.62, 0.52, 0.26)]],
	"k": [0.4, [Color(0.36, 0.42, 0.3), Color(0.3, 0.34, 0.28)]],
	"n": [0.25, [Color(0.82, 0.9, 0.95), Color(0.7, 0.8, 0.86)]],
	"t": [0.5, [Color(0.36, 0.66, 0.22)]],
}
## Per ground: wildflowers per cell, and their colours.
const WILDFLOWERS := {
	"g": [0.3, [Color(1.0, 0.9, 0.3), Color(1.0, 1.0, 1.0), Color(0.95, 0.4, 0.6)]],
	"f": [1.4, [Color(1.0, 0.35, 0.45), Color(1.0, 0.85, 0.25), Color(0.65, 0.5, 1.0), Color(1.0, 1.0, 1.0), Color(1.0, 0.6, 0.2)]],
	"a": [0.25, [Color(1.0, 0.75, 0.2), Color(0.9, 0.3, 0.2)]],
	"h": [0.2, [Color(0.75, 0.5, 1.0), Color(0.5, 1.0, 0.8)]],
	"z": [0.5, [Color(0.4, 1.0, 0.9), Color(1.0, 0.5, 1.0)]],
	"m": [0.2, [Color(0.95, 0.95, 0.6)]],
}
const GRASS_CHUNK := 12  # cells a side of each batch (drawn or not as one, by distance)

static var _tuft_mesh: ArrayMesh
static var _flower_mesh: ArrayMesh
static var _grass_shader: Shader


## The tufts and flowers over an open island's grounds (only a map with relief and blend layers), batched in
## chunks that fade out with distance. Where each goes comes from its cell alone, so it's the same every time.
static func grass(m: MapData, rect := Rect2i()) -> Node3D:
	if blend_layers(m).is_empty() or not bool(Session.settings.get("grass", true)) or not bool(m.extra.get("grass", true)):
		return null
	var phone := Session.phone_web()
	var keep := 0.45 if phone else 1.0
	if _grass_shader == null:
		_grass_shader = load("res://shaders/grass_tuft.gdshader")
		_tuft_mesh = _make_tuft(false)
		_flower_mesh = _make_tuft(true)
	var mat := ShaderMaterial.new()
	mat.shader = _grass_shader
	var pads := {}
	for n in m.nodes:
		var c := m.node_cell(n)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				pads[c + Vector2i(dx, dz)] = true
	var root := Node3D.new()
	root.name = "Grass"
	var rng := RandomNumberGenerator.new()
	for cz in range(0, m.depth, GRASS_CHUNK):
		for cx in range(0, m.width, GRASS_CHUNK):
			if rect.has_area() and not rect.intersects(Rect2i(cx, cz, GRASS_CHUNK, GRASS_CHUNK)):
				continue
			var tufts := PackedFloat32Array()  # (as MultiMesh.buffer has them: transform's rows, colour, custom data)
			var flowers := PackedFloat32Array()
			for z in range(cz, mini(cz + GRASS_CHUNK, m.depth)):
				for x in range(cx, mini(cx + GRASS_CHUNK, m.width)):
					var g := m.ground_at(x, z)
					if not TUFTS.has(g) and not WILDFLOWERS.has(g):
						continue
					if pads.has(Vector2i(x, z)) or not m.has_land(x, z):
						continue
					var k := m.corners(x, z)
					if maxf(maxf(k[0], k[1]), maxf(k[2], k[3])) - minf(minf(k[0], k[1]), minf(k[2], k[3])) > 3.0:
						continue  # (a rock face)
					rng.seed = hash(Vector2i(x, z)) ^ 0x5eed
					for kind in 2:
						var spec: Array = (TUFTS if kind == 0 else WILDFLOWERS).get(g, [0.0, []])
						var count: float = float(spec[0]) * keep
						var n := int(count) + (1 if rng.randf() < count - floorf(count) else 0)
						for i in n:
							var u := rng.randf()
							var v := rng.randf()
							var y := ((k[0] + u * (k[1] - k[0]) + v * (k[2] - k[1])) if u >= v
								else (k[0] + v * (k[3] - k[0]) + u * (k[2] - k[3]))) * STEP  # (MapData.surface_y)
							var cols: Array = spec[1]
							var col: Color = cols[rng.randi() % cols.size()]
							if kind == 0:  # (a little lighter or darker each: scaled down here, back up in the shader - see _make_tuft)
								col = col * ((0.85 + rng.randf() * 0.3) / TUFT_LIFT)
							var size := (1.1 + rng.randf() * 0.7) * (1.0 if kind == 0 else 1.3)
							var a := rng.randf() * TAU
							var ca := cos(a) * size
							var sa := sin(a) * size
							# (turned about its foot, and white: on its own the browser's renderer read the custom data - the tint - as nothing, black)
							var one := PackedFloat32Array([ca, 0.0, sa, (x + u) * CELL, 0.0, size * (0.8 + rng.randf() * 0.5), 0.0, y, -sa, 0.0, ca, (z + v) * CELL,
								1.0, 1.0, 1.0, 1.0, clampf(col.r, 0.0, 1.0), clampf(col.g, 0.0, 1.0), clampf(col.b, 0.0, 1.0), 1.0])
							if kind == 0:
								tufts.append_array(one)
							else:
								flowers.append_array(one)
			for kind in 2:
				var list := tufts if kind == 0 else flowers
				if list.is_empty():
					continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.use_custom_data = true
				mm.mesh = _tuft_mesh if kind == 0 else _flower_mesh
				mm.instance_count = list.size() / 20
				mm.buffer = list
				var mi := MultiMeshInstance3D.new()
				mi.name = "G_%d_%d_%d" % [cx / GRASS_CHUNK, cz / GRASS_CHUNK, kind]
				mi.multimesh = mm
				mi.material_override = mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 34.0 if phone else 52.0
				mi.visibility_range_end_margin = 6.0
				mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				root.add_child(mi)
	return root


## One tuft: five thin leaning blades round its middle, dark at the root and light at the tip (COLOR.a: how far up,
## for the sway). A flower: a stem and a little four-petal head on top (the head takes the tint, UV.x = 1).
const TUFT_LIFT := 1.15  # (a tuft's tint is stored this much darker, at most white, and its blades this much brighter)


static func _make_tuft(flower: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades := 2 if flower else 5
	for i in blades:
		var a := TAU * i / blades + 0.4
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * (0.035 if flower else 0.05)
		var h := 0.32 if flower else 0.2 + 0.08 * float(i % 3)
		var tip := dir * (0.03 if flower else 0.09) + Vector3(0, h, 0)
		# (vertex colours and the tufts' tints stay within 0..1 - the browser build keeps them in bytes, and a brighter-
		# than-white one wrapped round to nearly black there - and the blade's brightening rides in UV.y instead)
		var root := Color(0.44, 0.48, 0.4, 0.0) if not flower else Color(0.22, 0.45, 0.16, 0.0)
		var top := Color(1.0, 1.0, 0.88, 1.0) if not flower else Color(0.3, 0.6, 0.2, 1.0)
		for v in [[-side, root], [side, root], [tip, top]]:
			st.set_color(v[1])
			st.set_uv(Vector2(0.0, 1.0) if flower else Vector2(1.0, 1.25 * TUFT_LIFT))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	if flower:
		var c := Vector3(0, 0.32, 0)
		var r := 0.07
		var petals := [Vector3(r, 0.02, 0), Vector3(0, 0.02, r), Vector3(-r, 0.02, 0), Vector3(0, 0.02, -r)]
		for i in 4:
			for v in [c, c + petals[i], c + petals[(i + 1) % 4]]:
				st.set_color(Color(1, 1, 1, 1))
				st.set_uv(Vector2(1.0, 1.0))
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
	return st.commit()
