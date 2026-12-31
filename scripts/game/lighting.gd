class_name Lighting

## A stage's lights and look: ambient darkness per theme (with HDR 2D on, a
## CanvasModulate acts about squared, so 0.8 here darkens to roughly 0.65), a low sun that shows
## the terrain's relief (normal maps from tools/make_normals.py), glowing decor
## (torches, crystals, lanterns, jack-o'-lanterns...), lit lava and poison with a
## shimmering surface, lights on players, coins, fireballs and the goal, bloom,
## colour grading and a vignette. Presentation only: the simulation never reads
## any of it, so it can't affect online sync.

const THEMES := {
	"meadow": {"ambient": Color(0.96, 0.96, 0.97), "sun": 0.26, "sun_color": Color(1.0, 0.93, 0.78), "glow": 0.3,
		"vignette": 0.2, "saturation": 1.1, "contrast": 1.04, "players": 0.0, "pickups": 0.0},
	"snow": {"ambient": Color(0.95, 0.96, 0.99), "sun": 0.24, "sun_color": Color(0.9, 0.95, 1.0), "glow": 0.45,
		"vignette": 0.2, "saturation": 1.04, "contrast": 1.04, "players": 0.0, "pickups": 0.0},
	"cave": {"ambient": Color(0.81, 0.8, 0.9), "backdrop": Color(0.9, 0.9, 0.96), "sun": 0.0, "glow": 0.7,
		"vignette": 0.42, "saturation": 1.15, "contrast": 1.06, "players": 1.4, "pickups": 0.8},
	"castle": {"ambient": Color(0.88, 0.8, 0.81), "backdrop": Color(0.94, 0.9, 0.9), "sun": 0.0, "glow": 0.8,
		"vignette": 0.45, "saturation": 1.15, "contrast": 1.06, "players": 1.1, "pickups": 0.7},
	"haunt": {"ambient": Color(0.8, 0.81, 0.91), "backdrop": Color(0.92, 0.92, 0.98), "sun": 0.14,
		"sun_color": Color(0.55, 0.65, 1.0), "glow": 0.75, "vignette": 0.55, "saturation": 1.1, "contrast": 1.06,
		"players": 1.2, "pickups": 0.75},
	"manor": {"ambient": Color(0.86, 0.81, 0.85), "backdrop": Color(0.92, 0.9, 0.92), "sun": 0.0, "glow": 0.7,
		"vignette": 0.5, "saturation": 1.1, "contrast": 1.05, "players": 1.1, "pickups": 0.7},
	"west": {"ambient": Color(0.98, 0.94, 0.9), "sun": 0.32, "sun_color": Color(1.0, 0.78, 0.55), "glow": 0.4,
		"vignette": 0.28, "saturation": 1.12, "contrast": 1.06, "players": 0.0, "pickups": 0.0},
	"pirate": {"ambient": Color(0.97, 0.97, 0.98), "sun": 0.28, "sun_color": Color(1.0, 0.96, 0.85), "glow": 0.35,
		"vignette": 0.18, "saturation": 1.14, "contrast": 1.04, "players": 0.0, "pickups": 0.0},
	"desert": {"ambient": Color(1.0, 0.96, 0.9), "sun": 0.34, "sun_color": Color(1.0, 0.88, 0.65), "glow": 0.4,
		"vignette": 0.25, "saturation": 1.08, "contrast": 1.05, "players": 0.0, "pickups": 0.0},
	"alien": {"ambient": Color(0.8, 0.78, 0.92), "backdrop": Color(0.92, 0.9, 0.98), "sun": 0.12,
		"sun_color": Color(0.6, 1.0, 0.8), "glow": 0.85, "vignette": 0.5, "saturation": 1.2, "contrast": 1.07,
		"players": 1.2, "pickups": 0.8},
}
## Decor sprites (tools/make_art.py decor_N) that give off light: N -> [color, energy, radius px, flicker].
const DECOR_LIGHTS := {
	"cave": {0: [Color(0.45, 0.85, 1.0), 1.3, 210.0, false], 1: [Color(0.4, 1.0, 0.75), 1.2, 190.0, false],
		5: [Color(1.0, 0.75, 0.4), 1.8, 300.0, true], 7: [Color(0.45, 0.85, 1.0), 1.0, 180.0, false]},
	"snow": {2: [Color(0.6, 0.85, 1.0), 0.5, 130.0, false]},
	"castle": {0: [Color(1.0, 0.58, 0.22), 2.0, 340.0, true], 3: [Color(1.0, 0.8, 0.45), 1.4, 220.0, true]},
	"haunt": {1: [Color(1.0, 0.55, 0.15), 1.8, 280.0, true], 5: [Color(0.55, 1.0, 0.7), 1.2, 200.0, false]},
	"manor": {0: [Color(1.0, 0.8, 0.5), 1.8, 290.0, true], 6: [Color(1.0, 0.82, 0.55), 1.9, 340.0, true]},
	"west": {6: [Color(1.0, 0.8, 0.45), 1.2, 220.0, true]},
	"pirate": {6: [Color(1.0, 0.8, 0.45), 1.2, 220.0, true]},
	"desert": {7: [Color(1.0, 0.6, 0.2), 1.6, 280.0, true]},
	"alien": {0: [Color(0.45, 1.0, 0.85), 1.3, 210.0, false], 1: [Color(1.0, 0.4, 0.85), 1.2, 190.0, false],
		2: [Color(1.0, 0.25, 0.25), 1.0, 160.0, true], 5: [Color(0.5, 1.0, 0.35), 1.1, 180.0, false],
		6: [Color(0.75, 1.0, 0.35), 0.9, 160.0, false], 7: [Color(0.4, 0.85, 1.0), 1.2, 200.0, false]},
}
## How strongly a light's glow halo shows in the air (the halo is what makes a
## torch read on near-black backdrop art, which a Light2D alone barely brightens).
const HALO := 0.22
## Liquids that glow (lava, poison, goo); the rest (water) only shimmer.
const LIQUID_GLOW := {"castle": Color(1.0, 0.42, 0.1), "haunt": Color(0.45, 1.0, 0.35), "manor": Color(0.75, 0.35, 1.0),
	"alien": Color(0.5, 1.0, 0.25)}
## Entities that carry a light: type -> [color, energy, radius, in daylight too].
const ENTITY_LIGHTS := {
	"coin": [Color(1.0, 0.85, 0.35), 0.6, 90.0, false],
	"medal": [Color(1.0, 0.85, 0.4), 0.9, 150.0, true],
	"powerup": [Color(1.0, 0.95, 0.75), 0.7, 130.0, true],
	"goal": [Color(1.0, 0.85, 0.45), 1.0, 260.0, true],
	"goal_interact": [Color(1.0, 0.55, 0.45), 1.0, 260.0, true],
	"captive": [Color(0.75, 1.0, 0.7), 0.6, 140.0, false],
	"ghost": [Color(0.7, 0.6, 1.0), 0.6, 140.0, false],
	"firebar": [Color(1.0, 0.55, 0.2), 1.0, 220.0, true],
	"boss_phantom": [Color(0.75, 0.55, 1.0), 1.0, 260.0, true],
}

const VIGNETTE := """
shader_type canvas_item;
uniform float strength = 0.4;
void fragment() {
	vec2 uv = (UV - 0.5) * vec2(1.0, 0.82);
	float v = smoothstep(0.32, 0.86, length(uv)) * strength;
	COLOR = vec4(0.0, 0.0, 0.02, v);
}
"""
const SURFACE := """
shader_type canvas_item;
render_mode blend_add, unshaded;
uniform vec4 tint : source_color = vec4(1.0);
uniform float energy = 1.0;
varying vec2 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	float y = UV.y * 36.0;
	float wave = sin(wpos.x * 0.055 + TIME * 2.1) * 2.5 + sin(wpos.x * 0.13 - TIME * 1.6) * 1.5;
	float line = 1.0 - smoothstep(0.0, 3.5, abs(y - 12.0 - wave));
	float glint = pow(max(0.0, sin(wpos.x * 0.19 + TIME * 2.7) * sin(wpos.x * 0.043 - TIME * 1.2)), 5.0);
	float body = smoothstep(14.0, 36.0, y) * 0.18 * (0.75 + 0.25 * sin(wpos.x * 0.03 + TIME));
	COLOR = vec4(tint.rgb * energy, clamp(line * (0.3 + glint) + body, 0.0, 1.0));
}
"""

static var _radial: Texture2D
static var _soft: Texture2D
static var _halo_mat: CanvasItemMaterial
static var _unlit: CanvasItemMaterial
static var _vignette: Shader
static var _surface: Shader


static func spec(theme: String) -> Dictionary:
	return THEMES.get(theme, THEMES.meadow)


## Soft round light falloff, shared by every light.
static func radial() -> Texture2D:
	if _radial == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.6))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 256
		t.height = 256
		_radial = t
	return _radial


## Smoother falloff for halos: bright core, long faint tail, no visible rim.
static func soft() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.15, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_soft = t
	return _soft


## A soft additive glow in the air around a light, drawn behind the terrain
## (z -1) so it shows on the backdrop, not smeared over the ground.
static func halo(color: Color, radius: float, strength := HALO) -> Sprite2D:
	if _halo_mat == null:
		_halo_mat = CanvasItemMaterial.new()
		_halo_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_halo_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var h := Sprite2D.new()
	h.texture = soft()
	h.material = _halo_mat
	h.scale = Vector2.ONE * radius / 64.0
	h.modulate = Color(color, strength)
	h.z_index = -1
	return h


## Material for in-world text (speech bubbles, player tags): ignores the
## stage's lights and darkness, so it stays as authored (lit white blew out
## past 1.0 and bloomed into an unreadable glare).
static func unlit() -> CanvasItemMaterial:
	if _unlit == null:
		_unlit = CanvasItemMaterial.new()
		_unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unlit


static func clear_cache() -> void:
	_unlit = null
	_soft = null
	_halo_mat = null
	_radial = null
	_vignette = null
	_surface = null


static func make_light(color: Color, energy: float, radius: float, flicker := false, glow := 0.0) -> PointLight2D:
	var l: PointLight2D = Flicker.new() if flicker else PointLight2D.new()
	if glow > 0.0:
		var h := halo(color, radius * 0.75, glow)
		l.add_child(h)
		if l is Flicker:
			(l as Flicker).halo = h
	l.texture = radial()
	l.texture_scale = radius / 128.0
	l.color = color
	l.energy = energy
	l.height = 150.0
	l.blend_mode = Light2D.BLEND_MODE_ADD
	if l is Flicker:
		(l as Flicker).base = energy
	return l


## Everything for a stage, once its level and players exist (off in Settings
## for slower PCs: then the stage looks exactly as it did before lighting).
static func build(world: World) -> void:
	if not Session.settings.get("lighting", true):
		if realm() != "":  # (the Lighting setting off: still its Dark or Light version, plainly)
			var plain := CanvasModulate.new()
			plain.color = Color(0.5, 0.45, 0.62) if realm() == "dark" else Color(1.0, 0.98, 0.92)
			world.add_child(plain)
		return
	var theme := world.level.theme
	var s := realm_spec(spec(theme))
	var cm := CanvasModulate.new()
	cm.color = s.ambient
	world.add_child(cm)
	if s.has("backdrop"):
		for c in world.get_children():
			if c is ParallaxBackground:
				var bm := CanvasModulate.new()  # the backdrop is on its own canvas layer
				bm.color = s.backdrop
				c.add_child(bm)
	if s.sun > 0.0:
		var sun := DirectionalLight2D.new()
		sun.color = s.get("sun_color", Color.WHITE)
		sun.energy = s.sun
		sun.height = 0.45
		sun.rotation_degrees = -30.0
		sun.blend_mode = Light2D.BLEND_MODE_ADD
		world.add_child(sun)
	_decor_lights(world.level, theme)
	_liquids(world.level, theme)
	for p in world.players:
		var glow := PlayerGlow.new()
		glow.player = p
		glow.base = float(s.players)
		glow.texture = radial()
		glow.texture_scale = 340.0 / 128.0
		glow.height = 170.0
		glow.blend_mode = Light2D.BLEND_MODE_ADD
		glow.position = Vector2(0, -44)
		glow.color = Session.color_of(p.slot).lerp(Color.WHITE, 0.6)
		glow.halo = halo(glow.color, 150.0, 0.0)
		glow.add_child(glow.halo)
		p.add_child(glow)
	_post(world, s)


## The level's version as the party came into it from an island: "dark", "light", or "" (from the lobby).
static func realm() -> String:
	return Session.level_realm  # (set as the level starts: by sin or night from an island, by the clock from the lobby)


## A theme's look in the level's Dark version (dim, cold, drained, the players' own light all there is to see
## by) or its Light one (warm, golden, bright). Presentation only.
static func realm_spec(s: Dictionary) -> Dictionary:
	var r := realm()
	if r == "":
		return s
	s = s.duplicate()
	var amb: Color = s.ambient
	if r == "dark":
		s.ambient = Color(amb.r * 0.85, amb.g * 0.82, amb.b * 0.92)  # (the rest of the look is SoulLight's grade:
		s.sun = float(s.sun) * 0.5                                    #  a player of Light's circle shows the level light)
		s.sun_color = Color(0.6, 0.5, 0.95)
		s.vignette = 0.5
		s.saturation = float(s.saturation) * 0.9
		s.contrast = float(s.contrast) + 0.08
		s.players = maxf(float(s.players), 1.3)
		s.pickups = maxf(float(s.pickups), 0.8)
		s.glow = float(s.glow) + 0.2
	else:
		s.ambient = amb.lerp(Color(1.0, 0.97, 0.88), 0.3)
		s.sun = float(s.sun) + 0.12
		s.sun_color = Color(1.0, 0.88, 0.6)
		s.vignette = float(s.vignette) * 0.4
		s.saturation = float(s.saturation) + 0.08
		s.glow = float(s.glow) + 0.2
	return s


## A light for an entity that gives one off (World._create calls this).
static func attach(e: Node2D, theme: String) -> void:
	if not Session.settings.get("lighting", true):
		return
	var type := str(e.get("def").get("type", "")) if e.get("def") is Dictionary else ""
	var info: Array = ENTITY_LIGHTS.get(type, [])
	if type == "ball" and str(e.def.get("kind", "")) == "fire":
		info = [Color(1.0, 0.55, 0.2), 1.3, 180.0, true]
	if info.is_empty():
		return
	var dark: bool = spec(theme).players > 0.0
	if not dark and not info[3]:
		return
	var l := make_light(info[0], info[1] * (1.3 if dark else 0.6), info[2], type == "firebar", HALO * 0.6 if dark else 0.0)
	l.position = Vector2(0, -28)
	e.add_child(l)


static func _decor_lights(level: Level, theme: String) -> void:
	var lights: Dictionary = DECOR_LIGHTS.get(theme, {})
	if lights.is_empty() or level.decor == null:
		return
	var by_coords := {}
	for n: int in lights:
		by_coords[Art.tile_coords(theme, "decor_%d" % n)] = n
	var taken := {}
	for c: Vector2i in level.decor.get_used_cells():
		var n: Variant = by_coords.get(level.decor.get_cell_atlas_coords(c))
		if n == null:
			continue
		var bucket := Vector2i(c.x / 3, c.y / 3)  # no piles of lights on one spot
		if taken.has(bucket):
			continue
		taken[bucket] = true
		var info: Array = lights[n]
		var l := make_light(info[0], info[1], info[2], info[3], HALO * minf(info[1], 1.5))
		var hanging: bool = n >= 6
		l.position = Level.cell_rect(c).get_center() + Vector2(0, -8 if hanging else 10)
		if l is Flicker:
			(l as Flicker).phase = float(c.x * 7 + c.y * 13)
		level.add_child(l)


## A shimmering line on every liquid surface; lava, poison and goo also glow.
static func _liquids(level: Level, theme: String) -> void:
	if _surface == null:
		_surface = Shader.new()
		_surface.code = SURFACE
	var glow: Variant = LIQUID_GLOW.get(theme)
	for y in level.height:
		var x := 0
		while x < level.width:
			if level.ch_str(x, y) != "~" or level.ch_str(x, y - 1) == "~":
				x += 1
				continue
			var x0 := x
			while x < level.width and level.ch_str(x, y) == "~" and level.ch_str(x, y - 1) != "~":
				x += 1
			var rect := ColorRect.new()
			rect.position = Vector2(x0 * Level.TILE, y * Level.TILE - 12)
			rect.size = Vector2((x - x0) * Level.TILE, 36)
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var mat := ShaderMaterial.new()
			mat.shader = _surface
			mat.set_shader_parameter("tint", glow if glow != null else Color(0.8, 0.95, 1.0))
			mat.set_shader_parameter("energy", 1.6 if glow != null else 0.5)
			rect.material = mat
			rect.z_index = 5
			level.add_child(rect)
			if glow != null:
				for lx in range(x0, x, 4):
					var l := make_light(glow, 1.5, 300.0, true, HALO * 1.4)
					l.position = Vector2((lx + 0.5) * Level.TILE, y * Level.TILE + 20)
					(l as Flicker).halo.position.y = -70.0  # heat in the air over the surface
					(l as Flicker).phase = float(lx * 5 + y)
					level.add_child(l)


static func _post(world: Node, s: Dictionary) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = s.glow
	env.glow_strength = 1.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.adjustment_enabled = true
	env.adjustment_saturation = s.saturation
	env.adjustment_contrast = s.contrast
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	world.add_child(vignette_layer(s.vignette))


## A screen-darkening vignette over everything but the HUD (the stages and the world map).
static func vignette_layer(strength: float) -> CanvasLayer:
	if _vignette == null:
		_vignette = Shader.new()
		_vignette.code = VIGNETTE
	var layer := CanvasLayer.new()
	layer.name = "Vignette"
	layer.layer = 8  # over the stage and its front particles, under the HUD (10)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _vignette
	mat.set_shader_parameter("strength", strength)
	rect.material = mat
	layer.add_child(rect)
	return layer


## A torch-like light that wavers.
class Flicker extends PointLight2D:
	var base := 1.0
	var phase := 0.0
	var halo: Sprite2D
	var _t := 0.0
	var _halo_a := 0.0

	func _ready() -> void:
		if halo:
			_halo_a = halo.modulate.a

	func _process(delta: float) -> void:
		_t += delta
		var w := sin(_t * 11.0 + phase) * 0.5 + sin(_t * 23.0 + phase * 1.7) * 0.3 + sin(_t * 5.0 + phase * 0.3) * 0.2
		energy = base * (0.88 + 0.12 * w)
		if halo:
			halo.modulate.a = _halo_a * (0.85 + 0.15 * w)


## The light each player carries: soft in the dark themes, bright and
## rainbow-coloured under a Star anywhere, off while knocked out.
class PlayerGlow extends PointLight2D:
	var player: Player
	var base := 1.0
	var halo: Sprite2D
	var _tint := Color.WHITE

	func _ready() -> void:
		_tint = color

	func _process(_delta: float) -> void:
		if player.star_t > 0.0:
			visible = true
			energy = 1.6
			color = Color.from_hsv(fmod(Time.get_ticks_msec() / 400.0, 1.0), 0.6, 1.0)
			halo.modulate = Color(color, HALO)
		else:
			visible = base > 0.0 and not player.dead
			energy = base
			color = _tint
			halo.modulate = Color(color, HALO * 0.35 * minf(base, 1.0))
