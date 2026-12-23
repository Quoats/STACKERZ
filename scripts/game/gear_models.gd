class_name GearModels

## The power-ups as gear a player wears (PowerLooks): 3D models in BossModel's format, built in the players'
## rig units (one unit is a game pixel: a player is about 60 tall), each with its origin where it fastens -
## a foot's sole (x along the foot), a hand (x ahead, y up the held thing), the middle of the back (x
## forward), a shoulder - and drawn in the figures' toon style with ink lines. On 3D figures (RigModel.set_gear)
## they're worn on the joints; for the 2D sprites each is drawn from the side once (IconStudio "side|") and
## placed on the same joints, frame by frame.

const SCALE := 40.0  # (1 / BossModel.UNIT: a model unit is one rig unit)

const MODELS := {
	# ---------------------------------------------------------------- at the feet (one each foot)
	"gear_spring": {"parts": [
		{"name": "sole", "shape": "box", "size": [7.6, 1.4, 3.8], "at": [0.4, -0.7, 0], "color": "#e8483a", "accent": "#8a1a1a", "pattern": "bands", "cell": 0.6, "amount": 0.3},
		{"name": "cap", "shape": "box", "size": [6.4, 0.6, 3.2], "at": [0.4, -1.6, 0], "color": "#c8ccd8", "metal": true},
		{"name": "coil1", "shape": "ring", "size": [1.8, 0.42, 1.8], "at": [0.4, -2.4, 0], "color": "#f0584a", "accent": "#8a1a1a", "metal": true},
		{"name": "coil2", "shape": "ring", "size": [1.8, 0.42, 1.8], "at": [0.4, -3.4, 0], "color": "#f0584a", "accent": "#8a1a1a", "metal": true},
		{"name": "coil3", "shape": "ring", "size": [1.8, 0.42, 1.8], "at": [0.4, -4.4, 0], "color": "#f0584a", "accent": "#8a1a1a", "metal": true},
		{"name": "pad", "shape": "box", "size": [5.6, 1.0, 3.4], "at": [0.4, -5.4, 0], "color": "#3a3e50", "accent": "#16181e", "pattern": "bands", "cell": 0.5},
	], "anims": {"idle": [["coil2", "sy", 0.0, 0.08, 1.2, 0.0], ["coil3", "sy", 0.0, 0.08, 1.2, 0.2]]}},
	"gear_speed": {"parts": [
		{"name": "boot", "shape": "sphere", "size": [4.4, 2.4, 2.4], "at": [0.8, 0.2, 0], "color": "#3a7aff", "accent": "#16307a", "pattern": "bands", "cell": 0.8, "amount": 0.3},
		{"name": "toe", "shape": "sphere", "size": [1.8, 1.4, 2.0], "at": [3.8, -0.4, 0], "color": "#f2f4fa", "accent": "#8a90a8"},
		{"name": "sole", "shape": "box", "size": [8.0, 0.8, 2.8], "at": [0.8, -1.8, 0], "color": "#f2f4fa", "accent": "#8a90a8"},
		{"name": "stripe", "shape": "box", "size": [3.4, 0.5, 2.6], "at": [0.2, 0.9, 0], "color": "#ffd040", "glow": true},
		{"name": "wing", "shape": "cone", "size": [0.9, 3.0, 0.4], "at": [-2.6, 0.8, 2.0], "rot": [0, 0, 60], "mirror": true, "color": "#9ae8ff", "accent": "#3a8ac0", "glow": true},
	], "anims": {"idle": [["wing", "rz", 0.0, 10.0, 2.0, 0.0]]}},
	"gear_spurs": {"parts": [
		{"name": "boot", "shape": "sphere", "size": [4.2, 2.8, 2.4], "at": [0.6, 0.6, 0], "color": "#8a5232", "accent": "#4a2a18", "pattern": "grain", "cell": 0.6, "amount": 0.45},
		{"name": "shaft", "shape": "cyl", "size": [1.9, 3.6, 2.1], "at": [-0.6, 2.6, 0], "color": "#a8683c", "accent": "#5a3420", "pattern": "grain", "cell": 0.6},
		{"name": "cuff", "shape": "ring", "size": [2.0, 0.4, 2.2], "at": [-0.6, 4.4, 0], "color": "#e0b43a", "metal": true},
		{"name": "heel", "shape": "box", "size": [1.6, 1.4, 2.2], "at": [-2.2, -1.2, 0], "color": "#3a2214"},
		{"name": "spur", "shape": "ring", "size": [1.2, 0.3, 1.2], "at": [-3.8, -0.4, 0], "rot": [90, 0, 0], "color": "#f2c84b", "metal": true},
		{"name": "spur_hub", "shape": "sphere", "size": [0.5, 0.5, 0.5], "at": [-3.8, -0.4, 0], "color": "#fff1c8", "metal": true},
	], "anims": {"idle": [["spur", "rz", 0.0, 1.0, 0.5, 0.0, 0.0, "spin"]]}},
	"gear_moon": {"parts": [
		{"name": "boot", "shape": "sphere", "size": [4.6, 3.2, 3.0], "at": [0.6, 0.8, 0], "color": "#eef0f8", "accent": "#7a8098", "pattern": "bands", "cell": 1.0, "amount": 0.35},
		{"name": "band", "shape": "ring", "size": [3.0, 0.5, 3.0], "at": [0.2, 1.6, 0], "color": "#8a90a8", "metal": true},
		{"name": "sole", "shape": "cyl", "size": [4.4, 1.6, 3.0], "at": [0.6, -1.8, 0], "color": "#5a6078", "accent": "#2a3048", "metal": true},
		{"name": "glow", "shape": "cyl", "size": [3.6, 0.5, 2.4], "at": [0.6, -2.8, 0], "color": "#7ae0ff", "glow": true},
	], "anims": {"idle": [["glow", "s", 0.0, 0.12, 1.6, 0.0]]}},
	# ---------------------------------------------------------------- on the back
	"gear_wings": {"parts": [
		{"name": "root", "shape": "sphere", "size": [1.6, 1.6, 2.4], "at": [0, 0, 0], "color": "#8a2a4a", "accent": "#4a1028"},
		{"name": "wing", "shape": "sphere", "size": [1.0, 9.0, 6.4], "at": [-1.6, 4.0, 5.2], "rot": [-35, 0, 15], "mirror": true, "color": "#d83a5a", "accent": "#6a1028", "pattern": "scales", "cell": 1.4, "amount": 0.4},
		{"name": "bone", "parent": "wing", "shape": "limb", "size": [0.7, 0.4, 9.0], "at": [0.6, 4.4, -2.0], "rot": [0, 0, 0], "color": "#f0d8c0", "accent": "#a08070"},
		{"name": "claw", "parent": "wing", "shape": "cone", "size": [0.5, 1.6, 0.5], "at": [0.6, 4.8, -2.2], "color": "#f0d8c0"},
	], "anims": {"idle": [["wing", "rx", 0.0, 10.0, 0.8, 0.0]], "fly": [["wing", "rx", 0.0, 34.0, 4.0, 0.0]]}},
	"gear_jetpack": {"parts": [
		{"name": "plate", "shape": "box", "size": [1.4, 9.0, 7.0], "at": [0.6, 0, 0], "color": "#5a6078", "accent": "#2a3048", "metal": true},
		{"name": "tank", "shape": "cyl", "size": [2.2, 10.0, 2.2], "at": [-1.8, 0.4, 2.2], "mirror": true, "color": "#d8dce8", "accent": "#6a6e7c", "metal": true, "pattern": "bands", "cell": 1.2, "amount": 0.25},
		{"name": "stripe", "parent": "tank", "shape": "ring", "size": [2.3, 0.6, 2.3], "at": [0, 2.0, 0], "color": "#e8483a"},
		{"name": "cap", "parent": "tank", "shape": "sphere", "size": [2.2, 1.4, 2.2], "at": [0, 5.0, 0], "color": "#e8483a", "accent": "#8a1a1a"},
		{"name": "nozzle", "parent": "tank", "shape": "cone", "size": [1.6, 2.2, 1.6], "at": [0, -5.0, 0], "rot": [180, 0, 0], "color": "#3a3e50", "metal": true},
		{"name": "flame", "parent": "tank", "shape": "cone", "size": [1.3, 5.0, 1.3], "at": [0, -6.6, 0], "rot": [180, 0, 0], "color": "#ffb040", "accent": "#ff5020", "glow": true, "only": ["fly"]},
	], "anims": {"idle": [], "fly": [["flame", "sy", 0.0, 0.25, 9.0, 0.0]]}},
	# ---------------------------------------------------------------- on a shoulder
	"gear_parrot": {
		"eyes": [{"parent": "head", "at": [0.9, 0.5, 1.0], "size": 0.55, "white": "#ffffff", "iris": "#1f1420"}],
		"parts": [
			{"name": "body", "shape": "sphere", "size": [2.6, 3.4, 2.2], "at": [0, 3.2, 0], "rot": [0, 0, -15], "color": "#e8302a", "accent": "#7a1010", "pattern": "scales", "cell": 0.8, "amount": 0.35},
			{"name": "head", "shape": "sphere", "size": [2.0, 2.0, 1.9], "at": [0.8, 6.6, 0], "color": "#f04030", "accent": "#7a1010"},
			{"name": "beak", "parent": "head", "shape": "cone", "size": [0.7, 1.6, 0.7], "at": [1.8, -0.2, 0], "rot": [0, 0, -100], "color": "#f2c84b", "accent": "#8a6410"},
			{"name": "wing", "shape": "sphere", "size": [2.0, 3.0, 0.6], "at": [-0.4, 3.0, 2.0], "rot": [0, 0, -25], "mirror": true, "color": "#2a7aff", "accent": "#10307a", "pattern": "bands", "cell": 0.6},
			{"name": "tail", "shape": "limb", "size": [1.1, 0.4, 4.4], "at": [-1.4, 1.2, 0], "rot": [0, 0, -40], "color": "#2ac85a", "accent": "#106a2a", "pattern": "bands", "cell": 0.6},
			{"name": "foot", "shape": "sphere", "size": [0.8, 0.5, 0.6], "at": [0.4, 0.2, 0.7], "mirror": true, "color": "#3a3040"},
		],
		"anims": {"idle": [["head", "rz", 0.0, 8.0, 0.6, 0.0], ["wing", "rx", 0.0, 6.0, 1.0, 0.0], ["tail", "rz", -40.0, 6.0, 0.8, 0.0]]}},
	# ---------------------------------------------------------------- in a hand (x ahead, y up what's held)
	"gear_bow": {"parts": [
		{"name": "grip", "shape": "cyl", "size": [0.8, 2.4, 0.8], "at": [0, 0, 0], "color": "#5a3420", "accent": "#2a160a", "pattern": "grain", "cell": 0.4},
		{"name": "limb_t", "shape": "limb", "size": [0.7, 0.4, 6.6], "at": [0, 1.0, 0], "rot": [0, 0, 160], "color": "#a8683c", "accent": "#5a3420", "pattern": "grain", "cell": 0.6},
		{"name": "limb_b", "shape": "limb", "size": [0.7, 0.4, 6.6], "at": [0, -1.0, 0], "rot": [0, 0, 20], "color": "#a8683c", "accent": "#5a3420", "pattern": "grain", "cell": 0.6},
		{"name": "string", "shape": "box", "size": [0.2, 12.4, 0.2], "at": [-2.1, 0, 0], "color": "#f4f0e4"},
		{"name": "tip", "shape": "sphere", "size": [0.5, 0.5, 0.5], "at": [-2.1, 6.2, 0], "mirror": false, "color": "#f2c84b", "metal": true},
	], "anims": {"idle": []}},
	"gear_hammer": {"parts": [
		{"name": "handle", "shape": "cyl", "size": [0.6, 11.0, 0.6], "at": [0, 3.4, 0], "color": "#8a5232", "accent": "#4a2a18", "pattern": "grain", "cell": 0.6},
		{"name": "head", "shape": "box", "size": [6.0, 3.4, 3.4], "at": [0, 9.4, 0], "color": "#8a90a8", "accent": "#3a3e50", "metal": true, "pattern": "bands", "cell": 1.0, "amount": 0.3},
		{"name": "face", "shape": "box", "size": [0.6, 3.0, 3.0], "at": [3.2, 9.4, 0], "mirror": false, "color": "#d8dce8", "metal": true},
		{"name": "wrap", "shape": "ring", "size": [0.75, 0.3, 0.75], "at": [0, 0.4, 0], "color": "#e8483a"},
	], "anims": {"idle": []}},
	"gear_wand": {"parts": [
		{"name": "stick", "shape": "cyl", "size": [0.45, 8.0, 0.45], "at": [0, 3.0, 0], "color": "#7ae0ff", "accent": "#2a6aa0"},
		{"name": "loop", "shape": "ring", "size": [2.2, 0.35, 2.2], "at": [0, 8.6, 0], "rot": [90, 0, 0], "color": "#ff8ad8", "accent": "#a03a8a"},
		{"name": "film", "shape": "sphere", "size": [1.9, 1.9, 0.2], "at": [0, 8.6, 0], "color": "#c8f4ff", "glass": true},
		{"name": "bubble", "shape": "sphere", "size": [1.2, 1.2, 1.2], "at": [1.8, 11.0, 0], "color": "#e8fcff", "glass": true},
	], "anims": {"idle": [["bubble", "py", 0.0, 1.0, 0.8, 0.0], ["bubble", "s", 0.0, 0.2, 0.8, 0.0]]}},
	"gear_flower": {"parts": [
		{"name": "stem", "shape": "cyl", "size": [0.45, 6.0, 0.45], "at": [0, 2.4, 0], "color": "#3faa3a", "accent": "#1a5a1a"},
		{"name": "leaf", "shape": "sphere", "size": [1.6, 0.6, 1.0], "at": [1.0, 2.2, 0], "rot": [0, 0, 25], "color": "#5fc84a", "accent": "#2a6a2a"},
		{"name": "petals", "shape": "sphere", "size": [3.0, 3.0, 1.2], "at": [0, 6.6, 0], "color": "#ff6a20", "accent": "#c02010", "pattern": "bands", "cell": 0.6, "amount": 0.4},
		{"name": "face", "shape": "sphere", "size": [1.6, 1.6, 1.4], "at": [0, 6.6, 0.6], "color": "#ffe040", "glow": true},
	], "anims": {"idle": [["petals", "rz", 0.0, 6.0, 1.0, 0.0], ["face", "s", 0.0, 0.08, 2.0, 0.0]]}},
	"gear_lasso": {"parts": [
		{"name": "coil1", "shape": "ring", "size": [2.6, 0.45, 2.6], "at": [0, 0.6, 0], "rot": [90, 0, 10], "color": "#d8b07a", "accent": "#8a6a40", "pattern": "grain", "cell": 0.4},
		{"name": "coil2", "shape": "ring", "size": [2.4, 0.45, 2.4], "at": [0.3, 0.6, 0.6], "rot": [90, 0, -8], "color": "#c8a06a", "accent": "#7a5a30"},
		{"name": "coil3", "shape": "ring", "size": [2.2, 0.45, 2.2], "at": [-0.3, 0.6, -0.6], "rot": [90, 0, 4], "color": "#d8b07a", "accent": "#8a6a40"},
		{"name": "tail", "shape": "limb", "size": [0.4, 0.4, 4.0], "at": [0, -1.4, 0], "rot": [0, 0, 20], "color": "#d8b07a"},
	], "anims": {"idle": [["coil1", "rz", 10.0, 6.0, 1.0, 0.0]]}},
	"gear_cutlass": {"parts": [
		{"name": "grip", "shape": "cyl", "size": [0.55, 2.6, 0.55], "at": [0, 0, 0], "color": "#3a2214", "accent": "#1a0e08"},
		{"name": "guard", "shape": "ring", "size": [1.6, 0.4, 1.0], "at": [0, 1.6, 0], "color": "#f2c84b", "metal": true},
		{"name": "blade", "shape": "box", "size": [1.6, 11.0, 0.35], "at": [0.4, 7.2, 0], "rot": [0, 0, -6], "color": "#e8ecf6", "accent": "#7a8098", "metal": true, "pattern": "bands", "cell": 2.0, "amount": 0.2},
		{"name": "edge", "shape": "box", "size": [0.4, 10.6, 0.4], "at": [1.4, 7.0, 0], "rot": [0, 0, -6], "color": "#ffffff", "metal": true},
		{"name": "pommel", "shape": "sphere", "size": [0.8, 0.8, 0.8], "at": [0, -1.6, 0], "color": "#f2c84b", "metal": true},
	], "anims": {"idle": []}},
	"gear_disc": {"parts": [
		{"name": "disc", "shape": "cyl", "size": [3.6, 0.7, 3.6], "at": [0, 3.6, 0], "rot": [90, 0, 0], "color": "#f2c84b", "accent": "#9a6410", "metal": true, "pattern": "bands", "cell": 0.8},
		{"name": "core", "shape": "sphere", "size": [1.6, 1.6, 0.9], "at": [0, 3.6, 0], "color": "#fff1a0", "glow": true},
		{"name": "ray", "shape": "cone", "size": [0.7, 2.0, 0.4], "at": [0, 7.6, 0], "color": "#ffd040", "glow": true},
		{"name": "ray2", "shape": "cone", "size": [0.7, 2.0, 0.4], "at": [3.9, 3.6, 0], "rot": [0, 0, -90], "color": "#ffd040", "glow": true},
		{"name": "ray3", "shape": "cone", "size": [0.7, 2.0, 0.4], "at": [-3.9, 3.6, 0], "rot": [0, 0, 90], "color": "#ffd040", "glow": true},
	], "anims": {"idle": [["disc", "ry", 0.0, 0.5, 0.5, 0.0, 0.0, "spin"]]}},
	# the Sun Disc in flight (MapWeapons' thrown disc, not worn): lying flat, its face up, rays all round -
	# a gold disc banded like hammered metal, a pale faceted face, a glowing core, long and short rays
	# turning with it. Centred on its middle; MapWeapons sizes it (its own scale) and spins it.
	"gear_disc_fly": {"parts": [
		{"name": "disc", "shape": "cyl", "size": [6.0, 1.4, 6.0], "at": [0, 0, 0], "color": "#f2c84b", "accent": "#9a6410", "metal": true, "pattern": "bands", "cell": 1.2, "amount": 0.35},
		{"name": "rim", "shape": "ring", "size": [6.1, 0.55, 6.1], "at": [0, 0, 0], "color": "#ffd86a", "accent": "#8a5410", "metal": true},
		{"name": "face", "shape": "cyl", "size": [4.2, 1.8, 4.2], "at": [0, 0, 0], "color": "#ffe88a", "accent": "#c08a20", "pattern": "facets", "cell": 1.0, "amount": 0.3},
		{"name": "inner", "shape": "ring", "size": [3.1, 0.35, 3.1], "at": [0, 0.95, 0], "color": "#d8801a", "accent": "#7a3a08", "metal": true},
		{"name": "inner_b", "shape": "ring", "size": [3.1, 0.35, 3.1], "at": [0, -0.95, 0], "color": "#d8801a", "accent": "#7a3a08", "metal": true},
		{"name": "core", "shape": "sphere", "size": [2.0, 1.3, 2.0], "at": [0, 0, 0], "color": "#fff6c0", "glow": true},
		{"name": "ray0", "shape": "cone", "size": [0.6, 3.4, 1.6], "at": [6.0, 0, 0], "rot": [0, 0, -90], "color": "#ffd040", "accent": "#c07010", "glow": true},
		{"name": "ray1", "shape": "cone", "size": [0.6, 3.4, 1.6], "at": [4.24, 0, 4.24], "rot": [0, -45, -90], "color": "#ffd040", "accent": "#c07010", "glow": true},
		{"name": "ray2", "shape": "cone", "size": [0.6, 3.4, 1.6], "at": [0, 0, 6.0], "rot": [0, -90, -90], "color": "#ffd040", "accent": "#c07010", "glow": true},
		{"name": "ray3", "shape": "cone", "size": [0.6, 3.4, 1.6], "at": [-4.24, 0, 4.24], "rot": [0, -135, -90], "color": "#ffd040", "accent": "#c07010", "glow": true},
		{"name": "ray4", "shape": "cone", "size": [0.6, 3.4, 1.6], "at": [-6.0, 0, 0], "rot": [0, -180, -90], "color": "#ffd040", "accent": "#c07010", "glow": true},
		{"name": "ray5", "shape": "cone", "size": [0.6, 3.4, 1.6], "at": [-4.24, 0, -4.24], "rot": [0, -225, -90], "color": "#ffd040", "accent": "#c07010", "glow": true},
		{"name": "ray6", "shape": "cone", "size": [0.6, 3.4, 1.6], "at": [0, 0, -6.0], "rot": [0, -270, -90], "color": "#ffd040", "accent": "#c07010", "glow": true},
		{"name": "ray7", "shape": "cone", "size": [0.6, 3.4, 1.6], "at": [4.24, 0, -4.24], "rot": [0, -315, -90], "color": "#ffd040", "accent": "#c07010", "glow": true},
		{"name": "spark0", "shape": "cone", "size": [0.45, 2.0, 1.0], "at": [5.54, 0, 2.30], "rot": [0, -22.5, -90], "color": "#ff9a2a", "accent": "#a04008", "glow": true},
		{"name": "spark1", "shape": "cone", "size": [0.45, 2.0, 1.0], "at": [2.30, 0, 5.54], "rot": [0, -67.5, -90], "color": "#ff9a2a", "accent": "#a04008", "glow": true},
		{"name": "spark2", "shape": "cone", "size": [0.45, 2.0, 1.0], "at": [-2.30, 0, 5.54], "rot": [0, -112.5, -90], "color": "#ff9a2a", "accent": "#a04008", "glow": true},
		{"name": "spark3", "shape": "cone", "size": [0.45, 2.0, 1.0], "at": [-5.54, 0, 2.30], "rot": [0, -157.5, -90], "color": "#ff9a2a", "accent": "#a04008", "glow": true},
		{"name": "spark4", "shape": "cone", "size": [0.45, 2.0, 1.0], "at": [-5.54, 0, -2.30], "rot": [0, -202.5, -90], "color": "#ff9a2a", "accent": "#a04008", "glow": true},
		{"name": "spark5", "shape": "cone", "size": [0.45, 2.0, 1.0], "at": [-2.30, 0, -5.54], "rot": [0, -247.5, -90], "color": "#ff9a2a", "accent": "#a04008", "glow": true},
		{"name": "spark6", "shape": "cone", "size": [0.45, 2.0, 1.0], "at": [2.30, 0, -5.54], "rot": [0, -292.5, -90], "color": "#ff9a2a", "accent": "#a04008", "glow": true},
		{"name": "spark7", "shape": "cone", "size": [0.45, 2.0, 1.0], "at": [5.54, 0, -2.30], "rot": [0, -337.5, -90], "color": "#ff9a2a", "accent": "#a04008", "glow": true},
	], "anims": {"idle": [["core", "s", 0.0, 0.15, 3.0, 0.0]]}},
	# the Blaster in a 3D figure's hand (a level's 2D player has its own picture, HeldBlaster): a little sci-fi
	# pistol - white body, a teal stripe, grey barrel, a pink muzzle and a cyan charge light
	"gear_blaster": {"parts": [
		{"name": "grip", "shape": "box", "size": [1.4, 3.4, 1.2], "at": [0, 0.6, 0], "rot": [0, 0, -12], "color": "#33707a", "accent": "#183a40", "pattern": "bands", "cell": 0.5, "amount": 0.3},
		{"name": "body", "shape": "box", "size": [6.0, 2.2, 1.6], "at": [1.8, 3.0, 0], "color": "#e6ecf4", "accent": "#8a96a8", "pattern": "bands", "cell": 1.2, "amount": 0.2},
		{"name": "stripe", "shape": "box", "size": [4.2, 0.6, 1.7], "at": [1.4, 3.0, 0], "color": "#26c0c0", "accent": "#106060"},
		{"name": "barrel", "shape": "cyl", "size": [0.7, 2.4, 0.7], "at": [5.6, 3.2, 0], "rot": [0, 0, -90], "color": "#8a96a8", "accent": "#3a4050", "metal": true},
		{"name": "muzzle", "shape": "ring", "size": [0.8, 0.3, 0.8], "at": [6.9, 3.2, 0], "rot": [0, 0, 90], "color": "#ff70a0", "glow": true},
		{"name": "light", "shape": "sphere", "size": [0.6, 0.5, 0.6], "at": [0.8, 4.3, 0], "color": "#50f0ff", "glow": true},
	], "anims": {"idle": [["light", "s", 0.0, 0.25, 2.0, 0.0]]}},
	"gear_magnet": {"parts": [
		{"name": "bend", "shape": "ring", "size": [2.6, 0.9, 2.6], "at": [0, 2.0, 0], "rot": [90, 0, 0], "color": "#e8302a", "accent": "#7a1010"},
		{"name": "arm", "shape": "box", "size": [1.6, 4.4, 1.6], "at": [2.6, 4.6, 0], "mirror": false, "color": "#e8302a", "accent": "#7a1010"},
		{"name": "arm2", "shape": "box", "size": [1.6, 4.4, 1.6], "at": [-2.6, 4.6, 0], "color": "#e8302a", "accent": "#7a1010"},
		{"name": "tip", "shape": "box", "size": [1.7, 1.4, 1.7], "at": [2.6, 7.4, 0], "color": "#d8dce8", "metal": true},
		{"name": "tip2", "shape": "box", "size": [1.7, 1.4, 1.7], "at": [-2.6, 7.4, 0], "color": "#d8dce8", "metal": true},
	], "anims": {"idle": []}},
	"gear_claw": {"parts": [
		{"name": "cuff", "shape": "ring", "size": [2.0, 0.6, 2.0], "at": [-1.0, 0, 0], "rot": [0, 0, 90], "color": "#5a6078", "metal": true},
		{"name": "claw1", "shape": "cone", "size": [0.45, 3.4, 0.45], "at": [1.2, 0.8, 0], "rot": [0, 0, -75], "color": "#e8ecf6", "accent": "#7a8098", "metal": true},
		{"name": "claw2", "shape": "cone", "size": [0.45, 3.8, 0.45], "at": [1.4, 0, 0], "rot": [0, 0, -90], "color": "#e8ecf6", "accent": "#7a8098", "metal": true},
		{"name": "claw3", "shape": "cone", "size": [0.45, 3.4, 0.45], "at": [1.2, -0.8, 0], "rot": [0, 0, -105], "color": "#e8ecf6", "accent": "#7a8098", "metal": true},
	], "anims": {"idle": []}},
	# ---------------------------------------------------------------- not worn: a power-up's 3D picture alone
	"gear_triple": {"parts": [  # Triple Jump: three violet feathers fanned from a gold band (its sprite's)
		{"name": "f_left", "shape": "sphere", "size": [2.2, 8.4, 0.9], "at": [-2.2, 4.2, 0], "rot": [0, 0, 22], "color": "#a87ad8", "accent": "#5a3a8a", "pattern": "bands", "cell": 0.7, "amount": 0.35},
		{"name": "f_mid", "shape": "sphere", "size": [2.4, 9.6, 1.0], "at": [0, 5.0, 0.3], "color": "#c89aff", "accent": "#6a4aa0", "pattern": "bands", "cell": 0.7, "amount": 0.35},
		{"name": "f_right", "shape": "sphere", "size": [2.2, 8.4, 0.9], "at": [2.2, 4.2, 0], "rot": [0, 0, -22], "color": "#8a5ac8", "accent": "#4a2a7a", "pattern": "bands", "cell": 0.7, "amount": 0.35},
		{"name": "q_left", "parent": "f_left", "shape": "cyl", "size": [0.25, 8.0, 0.25], "at": [0, 0, 0.5], "color": "#3a2244"},
		{"name": "q_mid", "parent": "f_mid", "shape": "cyl", "size": [0.25, 9.2, 0.25], "at": [0, 0, 0.55], "color": "#3a2244"},
		{"name": "q_right", "parent": "f_right", "shape": "cyl", "size": [0.25, 8.0, 0.25], "at": [0, 0, 0.5], "color": "#3a2244"},
		{"name": "band", "shape": "ring", "size": [1.8, 0.8, 1.8], "at": [0, 0.2, 0.2], "color": "#f2c84b", "metal": true},
		{"name": "spark", "shape": "sphere", "size": [0.9, 0.9, 0.9], "at": [0, 10.4, 0.4], "color": "#f4e8ff", "glow": true},
	], "anims": {"idle": [["f_left", "rz", 0.0, 5.0, 1.4, 0.0], ["f_right", "rz", 0.0, 5.0, 1.4, 0.5], ["spark", "s", 0.0, 0.25, 2.0, 0.0]]}},
}


static func has(key: String) -> bool:
	return MODELS.has(key)


## How much bigger than life each is worn, so it reads at a glance (a held thing most of all).
const BIG := {"gear_spring": 1.3, "gear_speed": 1.3, "gear_spurs": 1.3, "gear_moon": 1.3, "gear_wings": 1.35,
	"gear_jetpack": 1.3, "gear_parrot": 1.45, "gear_claw": 1.5}
const HAND_BIG := 1.7


static func raw(key: String) -> Dictionary:
	var d: Dictionary = MODELS.get(key, {}).duplicate()
	if not d.is_empty():
		d["scale"] = SCALE * float(BIG.get(key, HAND_BIG))
	return d
