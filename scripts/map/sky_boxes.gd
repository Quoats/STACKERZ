class_name SkyBoxes extends RefCounted

## The world maps' skies (shaders/skybox.gdshader): a preset per world, picked by the map's theme - or by
## the map's own "skybox" (the World Editor's Skybox section). Each preset is the shader's settings; what
## it doesn't set keeps the shader's default.

const SHADER := preload("res://shaders/skybox.gdshader")

## In the World Editor's order: [id, name].
const LIST := [["sunny_day", "Sunny Day"], ["crystal_cavern", "Crystal Cavern"], ["frost_aurora", "Frost Aurora"],
	["ember_sky", "Ember Sky"], ["haunted_moon", "Haunted Moon"], ["stormy_night", "Stormy Night"],
	["golden_dusk", "Golden Dusk"], ["tropical", "Tropical Skies"], ["scorching_sun", "Scorching Sun"],
	["alien_nebula", "Alien Nebula"], ["cotton_candy", "Cotton Candy Sunset"], ["deep_space", "Deep Space"],
	["plain", "Plain (the theme's colours)"]]

## A theme's own sky (a map with no "skybox" of its own).
const BY_THEME := {"meadow": "sunny_day", "cave": "crystal_cavern", "snow": "frost_aurora", "castle": "ember_sky",
	"haunt": "haunted_moon", "manor": "stormy_night", "west": "golden_dusk", "pirate": "tropical",
	"desert": "scorching_sun", "alien": "alien_nebula"}

const PRESETS := {
	# World 1, Sunny Meadows: a bright blue day, big puffy clouds drifting by, a warm sun.
	"sunny_day": {top_color = Color("2f7ae5"), horizon_color = Color("bfe3ff"), bottom_color = Color("6f9ed8"),
		glow_color = Color("fff3c9"), glow_strength = 0.25, disc_dir = Vector3(0.35, 0.3, -1.0), disc_color = Color("fff1b8"),
		disc_size = 0.05, disc_glow = 0.5, clouds = 0.62, cloud_color = Color("ffffff"), cloud_shade = Color("b7c9e8"),
		cloud_scale = 1.1, cloud_speed = 0.012},
	# The caves: dark rock overhead with glowing crystal motes and a faint teal glow.
	"crystal_cavern": {top_color = Color("0b0a1a"), horizon_color = Color("1d2a4a"), bottom_color = Color("07060f"),
		glow_color = Color("3fe0d0"), glow_strength = 0.35, disc_size = 0.0, disc_glow = 0.0, stars = 1.4,
		star_color = Color("8ff7ff"), nebula = 0.45, nebula_a = Color("3a2a7a"), nebula_b = Color("1a6a7a"),
		sparks = 0.6, spark_rise = 0.25, spark_color = Color("9cf6ff")},
	# World 2, Frost Peaks: an icy night, the northern lights rippling, snow drifting down.
	"frost_aurora": {top_color = Color("0a1d3d"), horizon_color = Color("5b86b8"), bottom_color = Color("1c2d4a"),
		glow_color = Color("bfe9ff"), glow_strength = 0.25, disc_dir = Vector3(-0.45, 0.32, -1.0), disc_color = Color("e8f4ff"),
		disc_size = 0.035, disc_glow = 0.35, disc_crescent = 0.55, stars = 1.0, aurora = 1.0,
		aurora_a = Color("3dffa2"), aurora_b = Color("7a5cff"), sparks = 0.9, spark_rise = -0.6, spark_color = Color("ffffff")},
	# World 4, Dragon's Roost: a burning red sky, smoke rolling past, embers rising.
	"ember_sky": {top_color = Color("2a0d10"), horizon_color = Color("e2532a"), bottom_color = Color("3a1208"),
		glow_color = Color("ff8a3a"), glow_strength = 0.55, gradient_curve = 0.45, disc_dir = Vector3(0.2, 0.18, -1.0),
		disc_color = Color("ff6a2a"), disc_size = 0.07, disc_glow = 0.8, clouds = 0.55, cloud_color = Color("6a2c24"),
		cloud_shade = Color("2a1012"), cloud_scale = 0.9, cloud_stretch = 1.8, cloud_speed = 0.02, sparks = 1.2,
		spark_rise = 1.0, spark_color = Color("ffb04a")},
	# World 3, Spooky Hollow: a purple night under a huge moon, thin clouds sliding across it.
	"haunted_moon": {top_color = Color("120a24"), horizon_color = Color("4a2d6e"), bottom_color = Color("150c22"),
		glow_color = Color("9a6ad8"), glow_strength = 0.3, disc_dir = Vector3(0.25, 0.28, -1.0), disc_color = Color("efe6b8"),
		disc_size = 0.09, disc_glow = 0.55, stars = 1.1, star_color = Color("e0d8ff"), clouds = 0.35,
		cloud_color = Color("3c2a5a"), cloud_shade = Color("1a1030"), cloud_scale = 1.3, cloud_stretch = 2.2, cloud_speed = 0.008},
	# The manor: a storm - heavy cloud, lightning flashing through it.
	"stormy_night": {top_color = Color("101320"), horizon_color = Color("3a4258"), bottom_color = Color("0d0f18"),
		glow_color = Color("7a86a8"), glow_strength = 0.2, disc_size = 0.0, disc_glow = 0.0, clouds = 0.85,
		cloud_color = Color("4a5068"), cloud_shade = Color("1a1c28"), cloud_scale = 0.9, cloud_speed = 0.03, lightning = 1.0},
	# Wild West: a golden dusk, a fat low sun and long streaks of cloud.
	"golden_dusk": {top_color = Color("3b4a8a"), horizon_color = Color("ffb35a"), bottom_color = Color("6a3a2a"),
		glow_color = Color("ff9a3a"), glow_strength = 0.4, gradient_curve = 0.4, disc_dir = Vector3(0.0, 0.1, -1.0),
		disc_color = Color("ffc060"), disc_size = 0.085, disc_glow = 0.55, clouds = 0.4, cloud_color = Color("ffc58a"),
		cloud_shade = Color("8a4a6a"), cloud_scale = 0.8, cloud_stretch = 3.5, cloud_speed = 0.006},
	# Pirate Cove: a deep tropical blue, towering white clouds, a blazing sun.
	"tropical": {top_color = Color("1673d6"), horizon_color = Color("8fe6ff"), bottom_color = Color("2a9ac8"),
		glow_color = Color("e8fff8"), glow_strength = 0.3, disc_dir = Vector3(-0.3, 0.35, -1.0), disc_color = Color("fffbe0"),
		disc_size = 0.055, disc_glow = 0.5, clouds = 0.55, cloud_color = Color("ffffff"), cloud_shade = Color("9cc2e2"),
		cloud_scale = 0.75, cloud_speed = 0.015},
	# Sunscorch Desert: white-hot, a scorching sun, the horizon wobbling in the heat.
	"scorching_sun": {top_color = Color("4a86d0"), horizon_color = Color("eecf92"), bottom_color = Color("c89a5a"),
		glow_color = Color("ffe3a0"), glow_strength = 0.35, disc_dir = Vector3(0.15, 0.4, -1.0), disc_color = Color("fff6d0"),
		disc_size = 0.065, disc_glow = 0.55, clouds = 0.12, cloud_color = Color("fff8ea"), cloud_shade = Color("e0c8a0"),
		cloud_stretch = 3.0, shimmer = 1.0},
	# Planet Zorb: space - a green and violet nebula, a ringed planet, a second moon, stars everywhere.
	"alien_nebula": {top_color = Color("070418"), horizon_color = Color("1e3a3a"), bottom_color = Color("05030f"),
		glow_color = Color("5affb0"), glow_strength = 0.3, disc_dir = Vector3(0.45, 0.3, -1.0), disc_color = Color("b48cff"),
		disc_size = 0.08, disc_glow = 0.35, disc_rings = 0.8, disc2_dir = Vector3(-0.55, 0.22, -1.0),
		disc2_color = Color("9dffcf"), disc2_size = 0.03, disc2_crescent = 0.4, stars = 1.6, nebula = 0.9,
		nebula_a = Color("7a2aa8"), nebula_b = Color("1fa87a")},
	# Extras for your own worlds:
	"cotton_candy": {top_color = Color("5a6ad8"), horizon_color = Color("ffb0d0"), bottom_color = Color("a07ac8"),
		glow_color = Color("ffd0e8"), glow_strength = 0.28, disc_dir = Vector3(0.1, 0.12, -1.0), disc_color = Color("ffd6a8"),
		disc_size = 0.06, disc_glow = 0.45, clouds = 0.45, cloud_color = Color("ffd6ec"), cloud_shade = Color("b08ad8"),
		cloud_scale = 0.9, cloud_speed = 0.01},
	"deep_space": {top_color = Color("020208"), horizon_color = Color("0a0a1e"), bottom_color = Color("020208"),
		glow_color = Color("2a2a6a"), glow_strength = 0.2, disc_dir = Vector3(-0.3, 0.25, -1.0), disc_color = Color("ffd6a0"),
		disc_size = 0.05, disc_glow = 0.3, disc_rings = 0.0, stars = 2.0, nebula = 0.55, nebula_a = Color("2a3aa8"),
		nebula_b = Color("a82a6a")},
}


## The sky for a map: its own `skybox`, else its theme's.
static func id_for(theme: String, skybox := "") -> String:
	if skybox != "" and (PRESETS.has(skybox) or skybox == "plain"):
		return skybox
	return str(BY_THEME.get(theme, "sunny_day"))


static func name_of(id: String) -> String:
	for e: Array in LIST:
		if e[0] == id:
			return str(e[1])
	return id.capitalize()


## The horizon colour (fog, the haze toward the edge of the map, takes it).
static func horizon(id: String) -> Color:
	return (PRESETS.get(id, {}) as Dictionary).get("horizon_color", Color("cfe8ff"))


## The sky's material, or null for "plain" (the theme's old two-colour gradient).
static func material(id: String) -> ShaderMaterial:
	if not PRESETS.has(id):
		return null
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var p: Dictionary = PRESETS[id]
	for k in p:
		var v: Variant = p[k]
		m.set_shader_parameter(k, Vector3(v.r, v.g, v.b) if v is Color else v)
	return m
