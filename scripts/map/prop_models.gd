class_name PropModels extends RefCounted

## The world map's friends and props as 3D models (BossModel builds and poses them; its header has the format):
## every pet you can collect (built from its colours and features, as tools/ink_props.py draws its sprite),
## the mounts, the guides and the helper, the caged sprout's cage and the signs. Each matches its ink sprite's
## shapes and colours, every part with a second colour and a pattern so nothing is one flat colour, rounded
## throughout. Units are the sprite's pixels, feet on y = 0, facing +x. MapFollowers and MapProps put them on
## the map with the "models" setting (RigModel.wanted()); the billboards stay as the fallback.

const SADDLE := [
	{"name": "saddle", "shape": "sphere", "size": [3.8, 1.0, 4.4], "at": [0, 0, 0], "color": "#8a3a4a", "accent": "#4a1a2a", "pattern": "bands", "cell": 0.8, "amount": 0.35},
	{"name": "saddle_rim", "parent": "saddle", "shape": "ring", "size": [3.7, 0.35, 4.3], "at": [0, -0.4, 0], "color": "#c8a43a", "metal": true, "accent": "#8a6a20"},
	{"name": "horn_s", "parent": "saddle", "shape": "sphere", "size": [0.8, 1.0, 0.8], "at": [3.0, 0.8, 0], "color": "#6a2a3a", "accent": "#3a1020"},
]

const MODELS := {
	# ---------------------------------------------------------------- the world crowns (hidden on the islands)
	"crown_meadow": {
		"parts": [
			{"name": "band", "shape": "cyl", "size": [6.6, 4.2, 6.6], "at": [0, 2.7, 0], "color": "#4caa3e", "accent": "#2a6a24", "pattern": "scales", "cell": 0.9, "amount": 0.35},
			{"name": "rim_lo", "shape": "ring", "size": [6.75, 0.7, 6.75], "at": [0, 0.7, 0], "color": "#e8d070", "accent": "#9a7a20", "metal": true},
			{"name": "rim_hi", "shape": "ring", "size": [6.7, 0.55, 6.7], "at": [0, 4.8, 0], "color": "#e8d070", "accent": "#9a7a20", "metal": true},
			{"name": "velvet", "shape": "sphere", "size": [6.1, 1.6, 6.1], "at": [0, 4.6, 0], "color": "#7ac85a", "accent": "#3a7a2a", "pattern": "mottle", "cell": 0.8, "amount": 0.4},
			{"name": "petals0", "shape": "sphere", "size": [1.5, 0.55, 1.5], "at": [6.6, 5.4, 0.0], "color": "#ffffff", "accent": "#d8d8e8", "pattern": "bands", "cell": 0.4, "amount": 0.25},
			{"name": "eye0", "shape": "sphere", "size": [0.6, 0.45, 0.6], "at": [6.6, 5.75, 0.0], "color": "#ffd23a", "accent": "#c89010"},
			{"name": "leaf0", "shape": "sphere", "size": [1.2, 0.3, 0.6], "at": [6.07, 4.4, 0.0], "color": "#3a8a30", "accent": "#1f5a1a", "rot": [0, -0.0, 25]},
			{"name": "petals1", "shape": "sphere", "size": [1.5, 0.55, 1.5], "at": [4.12, 5.4, 5.16], "color": "#ffffff", "accent": "#d8d8e8", "pattern": "bands", "cell": 0.4, "amount": 0.25},
			{"name": "eye1", "shape": "sphere", "size": [0.6, 0.45, 0.6], "at": [4.12, 5.75, 5.16], "color": "#ffd23a", "accent": "#c89010"},
			{"name": "leaf1", "shape": "sphere", "size": [1.2, 0.3, 0.6], "at": [3.79, 4.4, 4.75], "color": "#3a8a30", "accent": "#1f5a1a", "rot": [0, -51.42857142857143, 25]},
			{"name": "petals2", "shape": "sphere", "size": [1.5, 0.55, 1.5], "at": [-1.47, 5.4, 6.43], "color": "#ffffff", "accent": "#d8d8e8", "pattern": "bands", "cell": 0.4, "amount": 0.25},
			{"name": "eye2", "shape": "sphere", "size": [0.6, 0.45, 0.6], "at": [-1.47, 5.75, 6.43], "color": "#ffd23a", "accent": "#c89010"},
			{"name": "leaf2", "shape": "sphere", "size": [1.2, 0.3, 0.6], "at": [-1.35, 4.4, 5.92], "color": "#3a8a30", "accent": "#1f5a1a", "rot": [0, -102.85714285714286, 25]},
			{"name": "petals3", "shape": "sphere", "size": [1.5, 0.55, 1.5], "at": [-5.95, 5.4, 2.86], "color": "#ffffff", "accent": "#d8d8e8", "pattern": "bands", "cell": 0.4, "amount": 0.25},
			{"name": "eye3", "shape": "sphere", "size": [0.6, 0.45, 0.6], "at": [-5.95, 5.75, 2.86], "color": "#ffd23a", "accent": "#c89010"},
			{"name": "leaf3", "shape": "sphere", "size": [1.2, 0.3, 0.6], "at": [-5.47, 4.4, 2.63], "color": "#3a8a30", "accent": "#1f5a1a", "rot": [0, -154.28571428571428, 25]},
			{"name": "petals4", "shape": "sphere", "size": [1.5, 0.55, 1.5], "at": [-5.95, 5.4, -2.86], "color": "#ffffff", "accent": "#d8d8e8", "pattern": "bands", "cell": 0.4, "amount": 0.25},
			{"name": "eye4", "shape": "sphere", "size": [0.6, 0.45, 0.6], "at": [-5.95, 5.75, -2.86], "color": "#ffd23a", "accent": "#c89010"},
			{"name": "leaf4", "shape": "sphere", "size": [1.2, 0.3, 0.6], "at": [-5.47, 4.4, -2.63], "color": "#3a8a30", "accent": "#1f5a1a", "rot": [0, -205.71428571428572, 25]},
			{"name": "petals5", "shape": "sphere", "size": [1.5, 0.55, 1.5], "at": [-1.47, 5.4, -6.43], "color": "#ffffff", "accent": "#d8d8e8", "pattern": "bands", "cell": 0.4, "amount": 0.25},
			{"name": "eye5", "shape": "sphere", "size": [0.6, 0.45, 0.6], "at": [-1.47, 5.75, -6.43], "color": "#ffd23a", "accent": "#c89010"},
			{"name": "leaf5", "shape": "sphere", "size": [1.2, 0.3, 0.6], "at": [-1.35, 4.4, -5.92], "color": "#3a8a30", "accent": "#1f5a1a", "rot": [0, -257.14285714285717, 25]},
			{"name": "petals6", "shape": "sphere", "size": [1.5, 0.55, 1.5], "at": [4.12, 5.4, -5.16], "color": "#ffffff", "accent": "#d8d8e8", "pattern": "bands", "cell": 0.4, "amount": 0.25},
			{"name": "eye6", "shape": "sphere", "size": [0.6, 0.45, 0.6], "at": [4.12, 5.75, -5.16], "color": "#ffd23a", "accent": "#c89010"},
			{"name": "leaf6", "shape": "sphere", "size": [1.2, 0.3, 0.6], "at": [3.79, 4.4, -4.75], "color": "#3a8a30", "accent": "#1f5a1a", "rot": [0, -308.57142857142856, 25]},
		],
		"anims": {"idle": [["root", "py", 0.0, 0.3, 0.6, 0.0]]},
	},
	"crown_frost": {
		"parts": [
			{"name": "band", "shape": "cyl", "size": [6.6, 4.2, 6.6], "at": [0, 2.7, 0], "color": "#8ad0f0", "accent": "#4a8ab8", "pattern": "mottle", "cell": 0.9, "amount": 0.35},
			{"name": "rim_lo", "shape": "ring", "size": [6.75, 0.7, 6.75], "at": [0, 0.7, 0], "color": "#e8f4ff", "accent": "#9ac0e0", "metal": true},
			{"name": "rim_hi", "shape": "ring", "size": [6.7, 0.55, 6.7], "at": [0, 4.8, 0], "color": "#e8f4ff", "accent": "#9ac0e0", "metal": true},
			{"name": "velvet", "shape": "sphere", "size": [6.1, 1.6, 6.1], "at": [0, 4.6, 0], "color": "#c8e8ff", "accent": "#7ab0d8", "pattern": "mottle", "cell": 0.8, "amount": 0.4},
			{"name": "spike0", "shape": "cone", "size": [0.9, 4.8, 0.9], "at": [6.2, 4.8, 0.0], "color": "#d8f4ff", "accent": "#7ac0e8", "pattern": "bands", "cell": 0.5, "amount": 0.3, "glow": true},
			{"name": "spike1", "shape": "cone", "size": [0.9, 3.2, 0.9], "at": [4.38, 4.8, 4.38], "color": "#d8f4ff", "accent": "#7ac0e8", "pattern": "bands", "cell": 0.5, "amount": 0.3, "glow": true},
			{"name": "spike2", "shape": "cone", "size": [0.9, 4.8, 0.9], "at": [0.0, 4.8, 6.2], "color": "#d8f4ff", "accent": "#7ac0e8", "pattern": "bands", "cell": 0.5, "amount": 0.3, "glow": true},
			{"name": "spike3", "shape": "cone", "size": [0.9, 3.2, 0.9], "at": [-4.38, 4.8, 4.38], "color": "#d8f4ff", "accent": "#7ac0e8", "pattern": "bands", "cell": 0.5, "amount": 0.3, "glow": true},
			{"name": "spike4", "shape": "cone", "size": [0.9, 4.8, 0.9], "at": [-6.2, 4.8, 0.0], "color": "#d8f4ff", "accent": "#7ac0e8", "pattern": "bands", "cell": 0.5, "amount": 0.3, "glow": true},
			{"name": "spike5", "shape": "cone", "size": [0.9, 3.2, 0.9], "at": [-4.38, 4.8, -4.38], "color": "#d8f4ff", "accent": "#7ac0e8", "pattern": "bands", "cell": 0.5, "amount": 0.3, "glow": true},
			{"name": "spike6", "shape": "cone", "size": [0.9, 4.8, 0.9], "at": [-0.0, 4.8, -6.2], "color": "#d8f4ff", "accent": "#7ac0e8", "pattern": "bands", "cell": 0.5, "amount": 0.3, "glow": true},
			{"name": "spike7", "shape": "cone", "size": [0.9, 3.2, 0.9], "at": [4.38, 4.8, -4.38], "color": "#d8f4ff", "accent": "#7ac0e8", "pattern": "bands", "cell": 0.5, "amount": 0.3, "glow": true},
			{"name": "sparkle", "shape": "star", "size": [1.6, 1.6, 1.6], "at": [0, 9.4, 0], "color": "#ffffff", "accent": "#bfe8ff", "glow": true},
		],
		"anims": {"idle": [["root", "py", 0.0, 0.3, 0.6, 0.0]]},
	},
	"crown_spooky": {
		"parts": [
			{"name": "band", "shape": "cyl", "size": [6.6, 4.2, 6.6], "at": [0, 2.7, 0], "color": "#e8e0c8", "accent": "#a8a088", "pattern": "grain", "cell": 0.9, "amount": 0.35},
			{"name": "rim_lo", "shape": "ring", "size": [6.75, 0.7, 6.75], "at": [0, 0.7, 0], "color": "#6a5a7a", "accent": "#3a2a4a", "metal": true},
			{"name": "rim_hi", "shape": "ring", "size": [6.7, 0.55, 6.7], "at": [0, 4.8, 0], "color": "#6a5a7a", "accent": "#3a2a4a", "metal": true},
			{"name": "velvet", "shape": "sphere", "size": [6.1, 1.6, 6.1], "at": [0, 4.6, 0], "color": "#3a2a4a", "accent": "#1a1022", "pattern": "mottle", "cell": 0.8, "amount": 0.4},
			{"name": "skull", "shape": "sphere", "size": [2.4, 2.4, 2.0], "at": [7.0, 3.4, 0], "color": "#f4f0e0", "accent": "#b0a890", "pattern": "mottle", "cell": 0.6, "amount": 0.3},
			{"name": "jaw", "shape": "sphere", "size": [1.6, 1.0, 1.4], "at": [7.2, 1.5, 0], "color": "#e8e0c8", "accent": "#a8a088"},
			{"name": "socket", "shape": "sphere", "size": [0.55, 0.65, 0.55], "at": [9.0, 3.6, 0.8], "color": "#1a1022", "mirror": true},
			{"name": "bone0", "shape": "cyl", "size": [0.45, 2.6, 0.45], "at": [5.54, 6.2, 3.2], "color": "#f0ead8", "accent": "#b8b098", "pattern": "bands", "cell": 0.5},
			{"name": "knob0", "shape": "sphere", "size": [0.7, 0.6, 0.7], "at": [5.54, 7.6, 3.2], "color": "#f4f0e0", "accent": "#b8b098"},
			{"name": "bone1", "shape": "cyl", "size": [0.45, 2.6, 0.45], "at": [0.0, 6.2, 6.4], "color": "#f0ead8", "accent": "#b8b098", "pattern": "bands", "cell": 0.5},
			{"name": "knob1", "shape": "sphere", "size": [0.7, 0.6, 0.7], "at": [0.0, 7.6, 6.4], "color": "#f4f0e0", "accent": "#b8b098"},
			{"name": "bone2", "shape": "cyl", "size": [0.45, 2.6, 0.45], "at": [-5.54, 6.2, 3.2], "color": "#f0ead8", "accent": "#b8b098", "pattern": "bands", "cell": 0.5},
			{"name": "knob2", "shape": "sphere", "size": [0.7, 0.6, 0.7], "at": [-5.54, 7.6, 3.2], "color": "#f4f0e0", "accent": "#b8b098"},
			{"name": "bone3", "shape": "cyl", "size": [0.45, 2.6, 0.45], "at": [-5.54, 6.2, -3.2], "color": "#f0ead8", "accent": "#b8b098", "pattern": "bands", "cell": 0.5},
			{"name": "knob3", "shape": "sphere", "size": [0.7, 0.6, 0.7], "at": [-5.54, 7.6, -3.2], "color": "#f4f0e0", "accent": "#b8b098"},
			{"name": "bone4", "shape": "cyl", "size": [0.45, 2.6, 0.45], "at": [-0.0, 6.2, -6.4], "color": "#f0ead8", "accent": "#b8b098", "pattern": "bands", "cell": 0.5},
			{"name": "knob4", "shape": "sphere", "size": [0.7, 0.6, 0.7], "at": [-0.0, 7.6, -6.4], "color": "#f4f0e0", "accent": "#b8b098"},
			{"name": "bone5", "shape": "cyl", "size": [0.45, 2.6, 0.45], "at": [5.54, 6.2, -3.2], "color": "#f0ead8", "accent": "#b8b098", "pattern": "bands", "cell": 0.5},
			{"name": "knob5", "shape": "sphere", "size": [0.7, 0.6, 0.7], "at": [5.54, 7.6, -3.2], "color": "#f4f0e0", "accent": "#b8b098"},
			{"name": "gem0", "shape": "gem", "size": [0.8, 1.1, 0.8], "at": [0.0, 2.8, 6.85], "color": "#a050e0", "accent": "#5a2090", "glow": true},
			{"name": "gem1", "shape": "gem", "size": [0.8, 1.1, 0.8], "at": [-6.85, 2.8, 0.0], "color": "#a050e0", "accent": "#5a2090", "glow": true},
			{"name": "gem2", "shape": "gem", "size": [0.8, 1.1, 0.8], "at": [-0.0, 2.8, -6.85], "color": "#a050e0", "accent": "#5a2090", "glow": true},
			{"name": "gem3", "shape": "gem", "size": [0.8, 1.1, 0.8], "at": [6.85, 2.8, -0.0], "color": "#a050e0", "accent": "#5a2090", "glow": true},
		],
		"anims": {"idle": [["root", "py", 0.0, 0.3, 0.6, 0.0]]},
	},
	"crown_roost": {
		"parts": [
			{"name": "band", "shape": "cyl", "size": [6.6, 4.2, 6.6], "at": [0, 2.7, 0], "color": "#c83a2a", "accent": "#7a1a12", "pattern": "scales", "cell": 0.9, "amount": 0.35},
			{"name": "rim_lo", "shape": "ring", "size": [6.75, 0.7, 6.75], "at": [0, 0.7, 0], "color": "#e8b040", "accent": "#9a6a10", "metal": true},
			{"name": "rim_hi", "shape": "ring", "size": [6.7, 0.55, 6.7], "at": [0, 4.8, 0], "color": "#e8b040", "accent": "#9a6a10", "metal": true},
			{"name": "velvet", "shape": "sphere", "size": [6.1, 1.6, 6.1], "at": [0, 4.6, 0], "color": "#7a1a12", "accent": "#3a0a08", "pattern": "mottle", "cell": 0.8, "amount": 0.4},
			{"name": "horn", "shape": "cone", "size": [1.3, 7.0, 1.3], "at": [0, 4.2, 6.0], "color": "#f0e4c8", "accent": "#a89470", "pattern": "bands", "cell": 0.7, "amount": 0.35, "rot": [-28, 0, 0], "mirror": true},
			{"name": "spike", "shape": "cone", "size": [1.2, 3.6, 1.2], "at": [6.3, 4.8, 0], "color": "#ffd23a", "accent": "#b88010", "metal": true},
			{"name": "ember", "shape": "gem", "size": [0.9, 1.2, 0.9], "at": [6.9, 2.8, 0], "color": "#ff8a2a", "accent": "#c84010", "glow": true},
			{"name": "tooth0", "shape": "cone", "size": [0.6, 1.4, 0.6], "at": [3.15, 4.8, 5.46], "color": "#e8b040", "accent": "#9a6a10", "metal": true},
			{"name": "tooth1", "shape": "cone", "size": [0.6, 1.4, 0.6], "at": [-3.15, 4.8, 5.46], "color": "#e8b040", "accent": "#9a6a10", "metal": true},
			{"name": "tooth2", "shape": "cone", "size": [0.6, 1.4, 0.6], "at": [-6.3, 4.8, 0.0], "color": "#e8b040", "accent": "#9a6a10", "metal": true},
			{"name": "tooth3", "shape": "cone", "size": [0.6, 1.4, 0.6], "at": [-3.15, 4.8, -5.46], "color": "#e8b040", "accent": "#9a6a10", "metal": true},
			{"name": "tooth4", "shape": "cone", "size": [0.6, 1.4, 0.6], "at": [3.15, 4.8, -5.46], "color": "#e8b040", "accent": "#9a6a10", "metal": true},
			{"name": "tooth5", "shape": "cone", "size": [0.6, 1.4, 0.6], "at": [6.3, 4.8, -0.0], "color": "#e8b040", "accent": "#9a6a10", "metal": true},
		],
		"anims": {"idle": [["root", "py", 0.0, 0.3, 0.6, 0.0]]},
	},
	"crown_west": {
		"parts": [
			{"name": "band", "shape": "cyl", "size": [6.6, 4.2, 6.6], "at": [0, 2.7, 0], "color": "#9a5a2a", "accent": "#5a3014", "pattern": "grain", "cell": 0.9, "amount": 0.35},
			{"name": "rim_lo", "shape": "ring", "size": [6.75, 0.7, 6.75], "at": [0, 0.7, 0], "color": "#c8a060", "accent": "#7a5a2a", "metal": true},
			{"name": "rim_hi", "shape": "ring", "size": [6.7, 0.55, 6.7], "at": [0, 4.8, 0], "color": "#c8a060", "accent": "#7a5a2a", "metal": true},
			{"name": "velvet", "shape": "sphere", "size": [6.1, 1.6, 6.1], "at": [0, 4.6, 0], "color": "#6a3a1a", "accent": "#3a1e0a", "pattern": "mottle", "cell": 0.8, "amount": 0.4},
			{"name": "badge", "shape": "star", "size": [2.6, 2.6, 2.6], "at": [7.1, 4.4, 0], "color": "#ffd23a", "accent": "#b88010", "rot": [0, 90, 0], "metal": true},
			{"name": "point0", "shape": "cone", "size": [1.0, 2.0, 1.0], "at": [5.18, 4.8, 3.76], "color": "#a8683a", "accent": "#5a3014", "pattern": "grain", "cell": 0.5},
			{"name": "point1", "shape": "cone", "size": [1.0, 2.0, 1.0], "at": [-1.98, 4.8, 6.09], "color": "#a8683a", "accent": "#5a3014", "pattern": "grain", "cell": 0.5},
			{"name": "point2", "shape": "cone", "size": [1.0, 2.0, 1.0], "at": [-6.4, 4.8, 0.0], "color": "#a8683a", "accent": "#5a3014", "pattern": "grain", "cell": 0.5},
			{"name": "point3", "shape": "cone", "size": [1.0, 2.0, 1.0], "at": [-1.98, 4.8, -6.09], "color": "#a8683a", "accent": "#5a3014", "pattern": "grain", "cell": 0.5},
			{"name": "point4", "shape": "cone", "size": [1.0, 2.0, 1.0], "at": [5.18, 4.8, -3.76], "color": "#a8683a", "accent": "#5a3014", "pattern": "grain", "cell": 0.5},
			{"name": "stud0", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [6.9, 2.6, 0.0], "color": "#d8d8e0", "accent": "#888898", "metal": true},
			{"name": "stud1", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [5.58, 2.6, 4.06], "color": "#d8d8e0", "accent": "#888898", "metal": true},
			{"name": "stud2", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [2.13, 2.6, 6.56], "color": "#d8d8e0", "accent": "#888898", "metal": true},
			{"name": "stud3", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [-2.13, 2.6, 6.56], "color": "#d8d8e0", "accent": "#888898", "metal": true},
			{"name": "stud4", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [-5.58, 2.6, 4.06], "color": "#d8d8e0", "accent": "#888898", "metal": true},
			{"name": "stud5", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [-6.9, 2.6, 0.0], "color": "#d8d8e0", "accent": "#888898", "metal": true},
			{"name": "stud6", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [-5.58, 2.6, -4.06], "color": "#d8d8e0", "accent": "#888898", "metal": true},
			{"name": "stud7", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [-2.13, 2.6, -6.56], "color": "#d8d8e0", "accent": "#888898", "metal": true},
			{"name": "stud8", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [2.13, 2.6, -6.56], "color": "#d8d8e0", "accent": "#888898", "metal": true},
			{"name": "stud9", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [5.58, 2.6, -4.06], "color": "#d8d8e0", "accent": "#888898", "metal": true},
		],
		"anims": {"idle": [["root", "py", 0.0, 0.3, 0.6, 0.0]]},
	},
	"crown_pirate": {
		"parts": [
			{"name": "band", "shape": "cyl", "size": [6.6, 4.2, 6.6], "at": [0, 2.7, 0], "color": "#2a2a34", "accent": "#121218", "pattern": "bands", "cell": 0.9, "amount": 0.35},
			{"name": "rim_lo", "shape": "ring", "size": [6.75, 0.7, 6.75], "at": [0, 0.7, 0], "color": "#e8b040", "accent": "#9a6a10", "metal": true},
			{"name": "rim_hi", "shape": "ring", "size": [6.7, 0.55, 6.7], "at": [0, 4.8, 0], "color": "#e8b040", "accent": "#9a6a10", "metal": true},
			{"name": "velvet", "shape": "sphere", "size": [6.1, 1.6, 6.1], "at": [0, 4.6, 0], "color": "#8a1a1a", "accent": "#4a0a0a", "pattern": "mottle", "cell": 0.8, "amount": 0.4},
			{"name": "stripe", "shape": "ring", "size": [6.8, 0.45, 6.8], "at": [0, 3.2, 0], "color": "#ffd23a", "accent": "#b88010", "metal": true},
			{"name": "skull", "shape": "sphere", "size": [1.6, 1.6, 1.4], "at": [6.9, 2.4, 0], "color": "#f4f0e0", "accent": "#b0a890", "pattern": "mottle", "cell": 0.5},
			{"name": "bone_a", "shape": "cyl", "size": [0.35, 4.0, 0.35], "at": [7.1, 2.4, 0], "color": "#f0ead8", "accent": "#b8b098", "rot": [45, 0, 0]},
			{"name": "bone_b", "shape": "cyl", "size": [0.35, 4.0, 0.35], "at": [7.1, 2.4, 0], "color": "#f0ead8", "accent": "#b8b098", "rot": [-45, 0, 0]},
			{"name": "point0", "shape": "cone", "size": [1.0, 2.6, 1.0], "at": [6.4, 4.8, 0.0], "color": "#ffd23a", "accent": "#b88010", "metal": true},
			{"name": "pearl0", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [6.4, 7.6, 0.0], "color": "#fff8f0", "accent": "#c8c0b8"},
			{"name": "point1", "shape": "cone", "size": [1.0, 2.6, 1.0], "at": [1.98, 4.8, 6.09], "color": "#ffd23a", "accent": "#b88010", "metal": true},
			{"name": "pearl1", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [1.98, 7.6, 6.09], "color": "#fff8f0", "accent": "#c8c0b8"},
			{"name": "point2", "shape": "cone", "size": [1.0, 2.6, 1.0], "at": [-5.18, 4.8, 3.76], "color": "#ffd23a", "accent": "#b88010", "metal": true},
			{"name": "pearl2", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [-5.18, 7.6, 3.76], "color": "#fff8f0", "accent": "#c8c0b8"},
			{"name": "point3", "shape": "cone", "size": [1.0, 2.6, 1.0], "at": [-5.18, 4.8, -3.76], "color": "#ffd23a", "accent": "#b88010", "metal": true},
			{"name": "pearl3", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [-5.18, 7.6, -3.76], "color": "#fff8f0", "accent": "#c8c0b8"},
			{"name": "point4", "shape": "cone", "size": [1.0, 2.6, 1.0], "at": [1.98, 4.8, -6.09], "color": "#ffd23a", "accent": "#b88010", "metal": true},
			{"name": "pearl4", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [1.98, 7.6, -6.09], "color": "#fff8f0", "accent": "#c8c0b8"},
		],
		"anims": {"idle": [["root", "py", 0.0, 0.3, 0.6, 0.0]]},
	},
	"crown_desert": {
		"parts": [
			{"name": "base", "shape": "cyl", "size": [5.4, 2.2, 5.4], "at": [0, 1.1, 0], "color": "#ffd23a", "accent": "#b88010", "metal": true, "pattern": "bands", "cell": 0.6, "amount": 0.3},
			{"name": "tier1", "shape": "cyl", "size": [5.0, 2.4, 5.0], "at": [0, 3.3, 0], "color": "#2a5ab8", "accent": "#12306a", "pattern": "bands", "cell": 0.6, "amount": 0.3},
			{"name": "tier2", "shape": "cyl", "size": [4.6, 2.4, 4.6], "at": [0, 5.7, 0], "color": "#ffd23a", "accent": "#b88010", "metal": true, "pattern": "bands", "cell": 0.6, "amount": 0.3},
			{"name": "tier3", "shape": "cyl", "size": [4.2, 2.4, 4.2], "at": [0, 8.1, 0], "color": "#2a5ab8", "accent": "#12306a", "pattern": "bands", "cell": 0.6, "amount": 0.3},
			{"name": "cap", "shape": "sphere", "size": [4.0, 1.4, 4.0], "at": [0, 9.4, 0], "color": "#ffd23a", "accent": "#b88010", "metal": true},
			{"name": "jewel", "shape": "gem", "size": [1.3, 2.0, 1.3], "at": [0, 10.0, 0], "color": "#3ac85a", "accent": "#1a7a2a", "glow": true},
			{"name": "cobra", "shape": "sphere", "size": [0.9, 1.6, 0.8], "at": [5.5, 3.6, 0], "color": "#ffd23a", "accent": "#b88010", "metal": true},
			{"name": "cobra_eye", "shape": "sphere", "size": [0.25, 0.25, 0.25], "at": [6.3, 4.4, 0.35], "color": "#c82a2a", "mirror": true},
		],
		"anims": {"idle": [["root", "py", 0.0, 0.3, 0.6, 0.0]]},
	},
	"crown_alien": {
		"parts": [
			{"name": "band", "shape": "cyl", "size": [6.6, 4.2, 6.6], "at": [0, 2.7, 0], "color": "#5ac86a", "accent": "#2a7a3a", "pattern": "mottle", "cell": 0.9, "amount": 0.35},
			{"name": "rim_lo", "shape": "ring", "size": [6.75, 0.7, 6.75], "at": [0, 0.7, 0], "color": "#a8f0b0", "accent": "#4aa060", "metal": true},
			{"name": "rim_hi", "shape": "ring", "size": [6.7, 0.55, 6.7], "at": [0, 4.8, 0], "color": "#a8f0b0", "accent": "#4aa060", "metal": true},
			{"name": "velvet", "shape": "sphere", "size": [6.1, 1.6, 6.1], "at": [0, 4.6, 0], "color": "#3a8a6a", "accent": "#1a4a3a", "pattern": "mottle", "cell": 0.8, "amount": 0.4},
			{"name": "stalk0", "shape": "cyl", "size": [0.3, 3.6, 0.3], "at": [5.8, 6.6, 0.0], "color": "#3a8a4a", "accent": "#1a4a2a", "pattern": "bands", "cell": 0.4},
			{"name": "bulb0", "shape": "sphere", "size": [0.95, 0.95, 0.95], "at": [5.8, 8.6, 0.0], "color": "#a8ff8a", "accent": "#4ac04a", "glow": true},
			{"name": "stalk1", "shape": "cyl", "size": [0.3, 4.6, 0.3], "at": [1.79, 6.6, 5.52], "color": "#3a8a4a", "accent": "#1a4a2a", "pattern": "bands", "cell": 0.4},
			{"name": "bulb1", "shape": "sphere", "size": [0.95, 0.95, 0.95], "at": [1.79, 9.6, 5.52], "color": "#a8ff8a", "accent": "#4ac04a", "glow": true},
			{"name": "stalk2", "shape": "cyl", "size": [0.3, 3.6, 0.3], "at": [-4.69, 6.6, 3.41], "color": "#3a8a4a", "accent": "#1a4a2a", "pattern": "bands", "cell": 0.4},
			{"name": "bulb2", "shape": "sphere", "size": [0.95, 0.95, 0.95], "at": [-4.69, 8.6, 3.41], "color": "#a8ff8a", "accent": "#4ac04a", "glow": true},
			{"name": "stalk3", "shape": "cyl", "size": [0.3, 4.6, 0.3], "at": [-4.69, 6.6, -3.41], "color": "#3a8a4a", "accent": "#1a4a2a", "pattern": "bands", "cell": 0.4},
			{"name": "bulb3", "shape": "sphere", "size": [0.95, 0.95, 0.95], "at": [-4.69, 9.6, -3.41], "color": "#a8ff8a", "accent": "#4ac04a", "glow": true},
			{"name": "stalk4", "shape": "cyl", "size": [0.3, 3.6, 0.3], "at": [1.79, 6.6, -5.52], "color": "#3a8a4a", "accent": "#1a4a2a", "pattern": "bands", "cell": 0.4},
			{"name": "bulb4", "shape": "sphere", "size": [0.95, 0.95, 0.95], "at": [1.79, 8.6, -5.52], "color": "#a8ff8a", "accent": "#4ac04a", "glow": true},
			{"name": "light0", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [6.9, 2.6, 0.0], "color": "#e8ffb0", "accent": "#7ad04a", "glow": true},
			{"name": "light1", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [3.45, 2.6, 5.98], "color": "#e8ffb0", "accent": "#7ad04a", "glow": true},
			{"name": "light2", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [-3.45, 2.6, 5.98], "color": "#e8ffb0", "accent": "#7ad04a", "glow": true},
			{"name": "light3", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [-6.9, 2.6, 0.0], "color": "#e8ffb0", "accent": "#7ad04a", "glow": true},
			{"name": "light4", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [-3.45, 2.6, -5.98], "color": "#e8ffb0", "accent": "#7ad04a", "glow": true},
			{"name": "light5", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [3.45, 2.6, -5.98], "color": "#e8ffb0", "accent": "#7ad04a", "glow": true},
		],
		"anims": {"idle": [["root", "py", 0.0, 0.3, 0.6, 0.0]]},
	},
	# ---------------------------------------------------------------- mounts (30x24, facing +x)
	"mount_lizard": {
		"eyes": [{"parent": "head", "at": [1.4, 1.2, 2.0], "size": 0.9, "white": "#1f1420", "pupil": false}],
		"saddle": [-1.5, 15.0, 0],
		"parts": [
			{"name": "body", "shape": "sphere", "size": [9.4, 4.6, 5.4], "at": [-1, 10.4, 0], "color": "#3fb07a", "accent": "#1f6a4a", "pattern": "scales", "cell": 2.4, "amount": 0.3},
			{"name": "belly", "shape": "sphere", "size": [6.4, 2.4, 4.6], "at": [-1, 8.2, 0], "color": "#c8f0a0", "accent": "#8ac070", "pattern": "bands", "cell": 1.0, "amount": 0.35},
			{"name": "ridge1", "shape": "cone", "size": [0.8, 2.0, 0.6], "at": [-7.4, 13.4, 0], "rot": [0, 0, 35], "color": "#2a7a52", "accent": "#164a30"},
			{"name": "ridge2", "shape": "cone", "size": [0.7, 1.7, 0.5], "at": [4.8, 14.2, 0], "rot": [0, 0, -20], "color": "#2a7a52", "accent": "#164a30"},
			{"name": "tail1", "shape": "limb", "size": [2.6, 1.8, 5.2], "at": [-9, 10, 0], "rot": [0, 0, -110], "color": "#3fb07a", "accent": "#1f6a4a", "pattern": "scales", "cell": 1.2},
			{"name": "tail2", "parent": "tail1", "shape": "limb", "size": [1.8, 0.7, 4.6], "at": [0, -5, 0], "rot": [0, 0, -30], "color": "#3fb07a", "accent": "#1f6a4a", "pattern": "scales", "cell": 1.0},
			{"name": "leg_f", "shape": "limb", "size": [1.4, 1.1, 6.6], "at": [5, 7.9, 3.6], "mirror": true, "color": "#399168", "accent": "#1f5a40", "pattern": "scales", "cell": 1.0},
			{"name": "foot_f", "parent": "leg_f", "shape": "sphere", "size": [1.6, 0.8, 1.4], "at": [0.6, -6.8, 0], "color": "#399168", "accent": "#1f5a40"},
			{"name": "leg_b", "shape": "limb", "size": [1.4, 1.1, 6.6], "at": [-5, 7.9, 3.6], "mirror": true, "color": "#399168", "accent": "#1f5a40", "pattern": "scales", "cell": 1.0},
			{"name": "foot_b", "parent": "leg_b", "shape": "sphere", "size": [1.6, 0.8, 1.4], "at": [0.6, -6.8, 0], "color": "#399168", "accent": "#1f5a40"},
			{"name": "neck", "shape": "limb", "size": [3.2, 2.8, 5.4], "at": [5.6, 11.6, 0], "rot": [0, 0, 130], "color": "#3fb07a", "accent": "#1f6a4a", "pattern": "scales", "cell": 1.2},
			{"name": "head", "shape": "sphere", "size": [3.6, 2.6, 3.0], "at": [11, 15.8, 0], "color": "#3fb07a", "accent": "#1f6a4a", "pattern": "scales", "cell": 1.0, "amount": 0.4},
			{"name": "snout", "parent": "head", "shape": "sphere", "size": [2.4, 1.5, 2.2], "at": [2.6, -0.6, 0], "color": "#4cc088", "accent": "#1f6a4a", "pattern": "mottle", "cell": 0.8},
			{"name": "nostril", "parent": "head", "shape": "sphere", "size": [0.3, 0.3, 0.3], "at": [4.8, -0.1, 0.8], "mirror": true, "color": "#1f1420"},
			{"name": "brow", "parent": "head", "shape": "sphere", "size": [1.3, 0.5, 1.0], "at": [1.5, 2.1, 1.8], "mirror": true, "color": "#2a7a52", "accent": "#164a30"},
		],
		"anims": {
			"run": [["leg_f", "rz", 0.0, 38.0, 4.0, 0.0, 0.5], ["leg_b", "rz", 0.0, 38.0, 4.0, 0.5, 0.5], ["root", "py", 0.0, 0.9, 7.0, 0.0], ["root", "rz", -6.0, 0.0, 1.0, 0.0], ["tail1", "ry", 0.0, 18.0, 3.5, 0.0], ["head", "rz", 4.0, 0.0, 1.0, 0.0]],
			"jump": [["leg_f", "rz", -38.0, 0.0, 1.0, 0.0], ["leg_b", "rz", 34.0, 0.0, 1.0, 0.0], ["root", "rz", 10.0, 0.0, 1.0, 0.0], ["tail1", "rz", -18.0, 0.0, 1.0, 0.0]],
			"flap": [["leg_f", "rz", 0.0, 40.0, 7.0, 0.0, 0.5], ["leg_b", "rz", 0.0, 40.0, 7.0, 0.5, 0.5], ["tail1", "ry", 0.0, 26.0, 7.0, 0.0], ["root", "py", 0.0, 0.6, 7.0, 0.0]],
			"idle": [["body", "sy", 0.0, 0.025, 0.8, 0.0], ["tail1", "ry", 0.0, 10.0, 0.6, 0.0], ["tail2", "ry", 0.0, 14.0, 0.6, 0.2],
				["neck", "rz", 0.0, 4.0, 0.4, 0.0], ["head", "rz", 0.0, -5.0, 0.4, 0.1]],
			"walk": [["leg_f", "rz", 0.0, 24.0, 2.0, 0.0, 0.5], ["leg_b", "rz", 0.0, 24.0, 2.0, 0.5, 0.5], ["root", "py", 0.0, 0.5, 4.0, 0.0],
				["tail1", "ry", 0.0, 14.0, 2.0, 0.0], ["head", "rz", 0.0, -4.0, 4.0, 0.0]],
		},
	},
	"mount_yak": {
		"eyes": [{"parent": "head", "at": [2.6, 0.8, 2.4], "size": 0.8, "white": "#1f1420", "pupil": false}],
		"saddle": [-1, 17.2, 0],
		"parts": [
			{"name": "body", "shape": "sphere", "size": [10.4, 6.0, 6.6], "at": [-1, 11.2, 0], "color": "#6a4a3a", "accent": "#3a2a22", "pattern": "grain", "cell": 1.2, "amount": 0.55},
			{"name": "hump", "shape": "sphere", "size": [5.0, 3.6, 5.4], "at": [3, 14.6, 0], "color": "#6a4a3a", "accent": "#3a2a22", "pattern": "grain", "cell": 1.0, "amount": 0.55},
			{"name": "fringe1", "shape": "limb", "size": [1.3, 0.6, 3.4], "at": [5, 6.8, 4.4], "rot": [-10, 0, 0], "mirror": true, "color": "#4a3428", "accent": "#2a1e18", "pattern": "grain", "cell": 0.5},
			{"name": "fringe2", "shape": "limb", "size": [1.3, 0.6, 3.6], "at": [0, 6.2, 5.4], "rot": [-10, 0, 0], "mirror": true, "color": "#4a3428", "accent": "#2a1e18", "pattern": "grain", "cell": 0.5},
			{"name": "fringe3", "shape": "limb", "size": [1.3, 0.6, 3.4], "at": [-5, 6.8, 4.6], "rot": [-10, 0, 0], "mirror": true, "color": "#4a3428", "accent": "#2a1e18", "pattern": "grain", "cell": 0.5},
			{"name": "fringe4", "shape": "limb", "size": [1.2, 0.6, 3.0], "at": [-9, 8, 2.6], "rot": [-10, 0, 0], "mirror": true, "color": "#4a3428", "accent": "#2a1e18", "pattern": "grain", "cell": 0.5},
			{"name": "leg_f", "shape": "limb", "size": [1.6, 1.4, 6.0], "at": [5.5, 7, 3.6], "mirror": true, "color": "#3a2a22", "accent": "#1f1612", "pattern": "grain", "cell": 0.6},
			{"name": "hoof_f", "parent": "leg_f", "shape": "sphere", "size": [1.5, 0.8, 1.4], "at": [0.3, -6.2, 0], "color": "#2a1e18", "accent": "#120c0a"},
			{"name": "leg_b", "shape": "limb", "size": [1.6, 1.4, 6.0], "at": [-6, 7, 3.6], "mirror": true, "color": "#3a2a22", "accent": "#1f1612", "pattern": "grain", "cell": 0.6},
			{"name": "hoof_b", "parent": "leg_b", "shape": "sphere", "size": [1.5, 0.8, 1.4], "at": [0.3, -6.2, 0], "color": "#2a1e18", "accent": "#120c0a"},
			{"name": "head", "shape": "sphere", "size": [3.8, 3.4, 3.6], "at": [10, 10.6, 0], "color": "#6a4a3a", "accent": "#3a2a22", "pattern": "grain", "cell": 0.8, "amount": 0.5},
			{"name": "muzzle", "parent": "head", "shape": "sphere", "size": [2.2, 2.0, 2.6], "at": [2.8, -1.2, 0], "color": "#4a3a30", "accent": "#2a1e18", "pattern": "mottle", "cell": 0.6},
			{"name": "nose", "parent": "head", "shape": "sphere", "size": [0.6, 0.7, 1.4], "at": [4.8, -0.8, 0], "color": "#8a6a64", "accent": "#4a3430"},
			{"name": "bangs", "parent": "head", "shape": "sphere", "size": [2.2, 1.6, 3.0], "at": [1.2, 2.2, 0], "color": "#4a3428", "accent": "#2a1e18", "pattern": "grain", "cell": 0.5},
			{"name": "ear", "parent": "head", "shape": "sphere", "size": [0.6, 0.9, 1.6], "at": [-1, 1.8, 3.6], "rot": [20, 0, 0], "mirror": true, "color": "#6a4a3a", "accent": "#3a2a22"},
			{"name": "horn", "parent": "head", "shape": "limb", "size": [1.0, 0.65, 4.0], "at": [0, 2.4, 2.2], "rot": [-95, 0, 0], "mirror": true, "color": "#ece4d4", "accent": "#a89878", "pattern": "bands", "cell": 0.5, "amount": 0.35},
			{"name": "horn_tip", "parent": "horn", "shape": "limb", "size": [0.65, 0.25, 2.6], "at": [0, -4.0, 0], "rot": [-55, 0, 0], "color": "#ece4d4", "accent": "#a89878", "pattern": "bands", "cell": 0.4},
			{"name": "tail1", "shape": "limb", "size": [0.8, 0.6, 4.8], "at": [-10.6, 13, 0], "rot": [0, 0, -25], "color": "#4a3428", "accent": "#2a1e18"},
			{"name": "tail_tuft", "parent": "tail1", "shape": "sphere", "size": [1.2, 1.8, 1.2], "at": [0, -5, 0], "color": "#3a2a22", "accent": "#1f1612", "pattern": "grain", "cell": 0.4},
		],
		"anims": {
			"run": [["leg_f", "rz", 0.0, 32.0, 3.4, 0.0, 0.5], ["leg_b", "rz", 0.0, 32.0, 3.4, 0.5, 0.5], ["root", "py", 0.0, 1.0, 6.0, 0.0], ["root", "rz", -5.0, 0.0, 1.0, 0.0], ["head", "rz", -8.0, 4.0, 6.0, 0.0]],
			"jump": [["leg_f", "rz", -32.0, 0.0, 1.0, 0.0], ["leg_b", "rz", 30.0, 0.0, 1.0, 0.0], ["root", "rz", 8.0, 0.0, 1.0, 0.0]],
			"idle": [["body", "sy", 0.0, 0.02, 0.6, 0.0], ["tail1", "rx", 0.0, 12.0, 0.7, 0.0], ["head", "rz", 0.0, 4.0, 0.35, 0.0],
				["fringe2", "rx", 0.0, 4.0, 0.6, 0.0], ["ear", "rx", 0.0, 8.0, 0.5, 0.3]],
			"walk": [["leg_f", "rz", 0.0, 20.0, 1.6, 0.0, 0.5], ["leg_b", "rz", 0.0, 20.0, 1.6, 0.5, 0.5], ["root", "py", 0.0, 0.5, 3.2, 0.0],
				["head", "rz", 0.0, 5.0, 3.2, 0.0]],
		},
	},
	"mount_bat": {
		"eyes": [{"parent": "head", "at": [2.6, 0.6, 1.5], "size": 0.8, "white": "#1f1420", "pupil": false}],
		"saddle": [-1, 15.8, 0],
		"parts": [
			{"name": "body", "shape": "sphere", "size": [7.0, 4.4, 5.0], "at": [0, 11.6, 0], "color": "#4a2f6a", "accent": "#2a1a40", "pattern": "mottle", "cell": 1.4, "amount": 0.45},
			{"name": "fluff", "shape": "sphere", "size": [3.0, 3.0, 4.0], "at": [4.6, 11, 0], "color": "#6a4a8a", "accent": "#3a2a5a", "pattern": "speckle", "cell": 0.6, "amount": 0.4},
			{"name": "head", "shape": "sphere", "size": [3.4, 3.0, 3.2], "at": [8, 12.6, 0], "color": "#4a2f6a", "accent": "#2a1a40", "pattern": "mottle", "cell": 1.0},
			{"name": "snout", "parent": "head", "shape": "sphere", "size": [1.2, 1.0, 1.6], "at": [3.0, -0.6, 0], "color": "#5a3a7a", "accent": "#2a1a40"},
			{"name": "nose", "parent": "head", "shape": "sphere", "size": [0.4, 0.35, 0.7], "at": [4.1, -0.3, 0], "color": "#d88aa8", "accent": "#8a4a68"},
			{"name": "fang", "parent": "head", "shape": "cone", "size": [0.25, 0.8, 0.25], "at": [3.3, -1.5, 0.5], "rot": [180, 0, 0], "mirror": true, "color": "#ece4d4"},
			{"name": "ear", "parent": "head", "shape": "cone", "size": [1.3, 4.0, 0.9], "at": [0, 2.0, 1.7], "rot": [20, 0, 0], "mirror": true, "color": "#4a2f6a", "accent": "#2a1a40", "pattern": "mottle", "cell": 0.8},
			{"name": "ear_in", "parent": "ear", "shape": "cone", "size": [0.7, 2.6, 0.35], "at": [0.5, 0.3, 0], "color": "#c87ab0", "accent": "#8a4a7a"},
			{"name": "wing_j", "shape": "sphere", "size": [0.8, 0.8, 0.8], "at": [0, 13.6, 4.0], "mirror": true, "color": "#4a2f6a", "accent": "#2a1a40"},
			{"name": "wing", "parent": "wing_j", "shape": "prism", "size": [0.6], "points": [[0, 0], [-8, 8.4], [-17, 3], [-12, -3.6], [-6.5, -2.4]], "at": [0, 0, 1.0], "rot": [-18, 0, 0],
				"color": "#5c347a", "accent": "#2a1a40", "pattern": "bands", "cell": 1.6, "amount": 0.4},
			{"name": "bone1", "parent": "wing", "shape": "limb", "size": [0.4, 0.22, 11.6], "at": [0, 0, 0.4], "rot": [0, 0, -136.4], "color": "#2a1a40"},
			{"name": "bone2", "parent": "wing", "shape": "limb", "size": [0.4, 0.22, 17.2], "at": [0, 0, 0.4], "rot": [0, 0, -100], "color": "#2a1a40"},
			{"name": "bone3", "parent": "wing", "shape": "limb", "size": [0.35, 0.2, 12.5], "at": [0, 0, 0.4], "rot": [0, 0, -73.3], "color": "#2a1a40"},
			{"name": "leg_f", "shape": "limb", "size": [1.0, 0.7, 6.8], "at": [3, 7.4, 2.4], "mirror": true, "color": "#4a2f6a", "accent": "#2a1a40"},
			{"name": "claw_f", "parent": "leg_f", "shape": "sphere", "size": [1.0, 0.6, 1.2], "at": [0.4, -7.0, 0], "color": "#2a1a40"},
			{"name": "leg_b", "shape": "limb", "size": [1.0, 0.7, 6.8], "at": [-3, 7.4, 2.4], "mirror": true, "color": "#4a2f6a", "accent": "#2a1a40"},
			{"name": "claw_b", "parent": "leg_b", "shape": "sphere", "size": [1.0, 0.6, 1.2], "at": [0.4, -7.0, 0], "color": "#2a1a40"},
			{"name": "tail1", "shape": "cone", "size": [0.8, 2.6, 0.8], "at": [-6.6, 11.4, 0], "rot": [0, 0, 110], "color": "#4a2f6a", "accent": "#2a1a40"},
		],
		"anims": {
			"run": [["wing_j", "rx", 0.0, 30.0, 6.0, 0.0], ["leg_f", "rz", 0.0, 28.0, 4.4, 0.0, 0.5], ["leg_b", "rz", 0.0, 28.0, 4.4, 0.5, 0.5], ["root", "py", 0.0, 0.8, 6.0, 0.0]],
			"jump": [["wing_j", "rx", 0.0, 40.0, 5.0, 0.0], ["leg_f", "rz", -20.0, 0.0, 1.0, 0.0], ["leg_b", "rz", 20.0, 0.0, 1.0, 0.0]],
			"idle": [["wing_j", "rx", 0.0, 10.0, 0.9, 0.0], ["body", "sy", 0.0, 0.025, 0.9, 0.0], ["ear", "rx", 0.0, 6.0, 0.6, 0.0], ["head", "rz", 0.0, 4.0, 0.45, 0.0]],
			"walk": [["leg_f", "rz", 0.0, 22.0, 2.2, 0.0, 0.5], ["leg_b", "rz", 0.0, 22.0, 2.2, 0.5, 0.5], ["wing_j", "rx", 0.0, 14.0, 2.2, 0.0], ["root", "py", 0.0, 0.4, 4.4, 0.0]],
			"flap": [["wing_j", "rx", 0.0, 40.0, 3.0, 0.0], ["root", "py", 2.0, 1.2, 3.0, 0.25]],
		},
	},
	"mount_horse": {
		"eyes": [{"parent": "head", "at": [1.6, 0.9, 1.9], "size": 0.75, "white": "#1f1420", "pupil": false}],
		"saddle": [-1.5, 15.8, 0],
		"parts": [
			{"name": "body", "shape": "sphere", "size": [9.0, 4.4, 5.0], "at": [-1, 11.6, 0], "color": "#8a5a3a", "accent": "#5a3422", "pattern": "mottle", "cell": 3.0, "amount": 0.3},
			{"name": "chest", "shape": "sphere", "size": [3.6, 3.6, 4.4], "at": [5.6, 11.8, 0], "color": "#8a5a3a", "accent": "#5a3422", "pattern": "mottle", "cell": 2.0, "amount": 0.3},
			{"name": "rump", "shape": "sphere", "size": [4.0, 4.0, 4.6], "at": [-6.4, 12, 0], "color": "#8a5a3a", "accent": "#5a3422", "pattern": "mottle", "cell": 2.0, "amount": 0.3},
			{"name": "leg_f", "shape": "limb", "size": [1.3, 0.9, 8.4], "at": [6, 9.2, 3.2], "mirror": true, "color": "#8a5a3a", "accent": "#5a3422", "pattern": "grain", "cell": 1.0},
			{"name": "sock_f", "parent": "leg_f", "shape": "sphere", "size": [1.05, 1.3, 1.05], "at": [0, -7.2, 0], "color": "#ece4d4", "accent": "#b8ac98"},
			{"name": "hoof_f", "parent": "leg_f", "shape": "sphere", "size": [1.2, 0.9, 1.2], "at": [0, -8.6, 0], "color": "#2a1e18", "accent": "#120c0a"},
			{"name": "leg_b", "shape": "limb", "size": [1.3, 0.9, 8.4], "at": [-7, 9.2, 3.2], "mirror": true, "color": "#8a5a3a", "accent": "#5a3422", "pattern": "grain", "cell": 1.0},
			{"name": "hoof_b", "parent": "leg_b", "shape": "sphere", "size": [1.2, 0.9, 1.2], "at": [0, -8.6, 0], "color": "#2a1e18", "accent": "#120c0a"},
			{"name": "neck", "shape": "limb", "size": [3.4, 2.6, 6.6], "at": [6, 12.8, 0], "rot": [0, 0, 151], "color": "#8a5a3a", "accent": "#5a3422", "pattern": "mottle", "cell": 1.6, "amount": 0.3},
			{"name": "head", "shape": "sphere", "size": [3.6, 2.2, 2.4], "at": [11, 19.2, 0], "rot": [0, 0, -25], "color": "#8a5a3a", "accent": "#5a3422", "pattern": "mottle", "cell": 1.2, "amount": 0.3},
			{"name": "muzzle", "shape": "sphere", "size": [2.0, 1.8, 2.1], "at": [13.6, 17.8, 0], "color": "#a87a5a", "accent": "#6a4a32", "pattern": "mottle", "cell": 0.8},
			{"name": "bridle", "shape": "ring", "size": [1.9, 0.25, 2.0], "at": [13.2, 17.9, 0], "rot": [0, 0, 70], "color": "#4a2a1a"},
			{"name": "nostril", "shape": "sphere", "size": [0.3, 0.35, 0.3], "at": [15.4, 17.6, 0.8], "mirror": true, "color": "#1f1420"},
			{"name": "ear", "shape": "cone", "size": [0.8, 2.6, 0.6], "at": [9.6, 21, 1.2], "rot": [15, 0, 10], "mirror": true, "color": "#8a5a3a", "accent": "#5a3422"},
			{"name": "mane1", "shape": "sphere", "size": [1.0, 1.7, 1.4], "at": [4.5, 15.1, 0], "rot": [0, 0, 30], "color": "#3a2a22", "accent": "#1f1612", "pattern": "grain", "cell": 0.5},
			{"name": "mane2", "shape": "sphere", "size": [1.0, 1.7, 1.4], "at": [5.3, 16.6, 0], "rot": [0, 0, 30], "color": "#3a2a22", "accent": "#1f1612", "pattern": "grain", "cell": 0.5},
			{"name": "mane3", "shape": "sphere", "size": [1.0, 1.7, 1.4], "at": [6.1, 18.0, 0], "rot": [0, 0, 30], "color": "#3a2a22", "accent": "#1f1612", "pattern": "grain", "cell": 0.5},
			{"name": "mane4", "shape": "sphere", "size": [1.0, 1.6, 1.3], "at": [6.9, 19.5, 0], "rot": [0, 0, 30], "color": "#3a2a22", "accent": "#1f1612", "pattern": "grain", "cell": 0.5},
			{"name": "forelock", "shape": "sphere", "size": [1.4, 0.9, 1.4], "at": [10.6, 21.0, 0], "color": "#3a2a22", "accent": "#1f1612", "pattern": "grain", "cell": 0.4},
			{"name": "tail1", "shape": "limb", "size": [1.6, 1.1, 5.0], "at": [-10, 13, 0], "rot": [0, 0, -30], "color": "#3a2a22", "accent": "#1f1612", "pattern": "grain", "cell": 0.5},
			{"name": "tail2", "parent": "tail1", "shape": "limb", "size": [1.1, 0.5, 4.0], "at": [0, -5, 0], "rot": [0, 0, 15], "color": "#3a2a22", "accent": "#1f1612", "pattern": "grain", "cell": 0.5},
		],
		"anims": {
			"run": [["leg_f", "rz", 0.0, 42.0, 4.0, 0.0, 0.5], ["leg_b", "rz", 0.0, 42.0, 4.0, 0.5, 0.5], ["root", "py", 0.0, 1.2, 6.4, 0.0], ["root", "rz", -6.0, 3.0, 6.4, 0.0], ["neck", "rz", 0.0, 8.0, 6.4, 0.0], ["tail1", "ry", 0.0, 20.0, 3.2, 0.0]],
			"jump": [["leg_f", "rz", -45.0, 0.0, 1.0, 0.0], ["leg_b", "rz", 40.0, 0.0, 1.0, 0.0], ["root", "rz", 12.0, 0.0, 1.0, 0.0], ["neck", "rz", 10.0, 0.0, 1.0, 0.0]],
			"idle": [["body", "sy", 0.0, 0.02, 0.7, 0.0], ["tail1", "ry", 0.0, 12.0, 0.6, 0.0], ["tail2", "ry", 0.0, 10.0, 0.6, 0.25],
				["neck", "rz", 0.0, 3.0, 0.35, 0.0], ["ear", "rx", 0.0, 8.0, 0.5, 0.0]],
			"walk": [["leg_f", "rz", 0.0, 26.0, 2.4, 0.0, 0.5], ["leg_b", "rz", 0.0, 26.0, 2.4, 0.5, 0.5], ["root", "py", 0.0, 0.6, 4.8, 0.0],
				["neck", "rz", 0.0, 5.0, 4.8, 0.0], ["tail1", "rz", 0.0, 10.0, 2.4, 0.0]],
		},
	},
	"mount_turtle": {
		"eyes": [{"parent": "head", "at": [2.4, 0.8, 1.8], "size": 0.8, "white": "#1f1420", "pupil": false}],
		"saddle": [-1, 18.0, 0],
		"parts": [
			{"name": "body", "shape": "sphere", "size": [10.4, 6.4, 7.4], "at": [-1, 11.4, 0], "color": "#4a7a3a", "accent": "#2a4a22", "pattern": "scales", "cell": 3.0, "amount": 0.5},
			{"name": "bump1", "shape": "sphere", "size": [2.6, 1.0, 2.4], "at": [-6.6, 16.2, 0], "rot": [0, 0, 30], "color": "#5a8a46", "accent": "#2a4a22", "pattern": "scales", "cell": 0.8},
			{"name": "bump2", "shape": "sphere", "size": [2.6, 1.0, 2.4], "at": [4.6, 16.4, 0], "rot": [0, 0, -30], "color": "#5a8a46", "accent": "#2a4a22", "pattern": "scales", "cell": 0.8},
			{"name": "rim", "shape": "ring", "size": [7.6, 0.7, 5.4], "at": [-1, 6.9, 0], "color": "#3a6a2e", "accent": "#1a3a14", "pattern": "bands", "cell": 1.0},
			{"name": "plastron", "shape": "sphere", "size": [6.8, 1.4, 4.9], "at": [-1, 6.4, 0], "color": "#c8c890", "accent": "#8a8a50", "pattern": "bands", "cell": 1.2, "amount": 0.4},
			{"name": "leg_f", "shape": "limb", "size": [1.9, 1.7, 5.6], "at": [5, 6.8, 4.4], "mirror": true, "color": "#7ab06a", "accent": "#3a6a2e", "pattern": "mottle", "cell": 0.8},
			{"name": "foot_f", "parent": "leg_f", "shape": "sphere", "size": [2.0, 0.9, 1.9], "at": [0.4, -5.8, 0], "color": "#7ab06a", "accent": "#3a6a2e"},
			{"name": "leg_b", "shape": "limb", "size": [1.9, 1.7, 5.6], "at": [-6.5, 6.8, 4.4], "mirror": true, "color": "#7ab06a", "accent": "#3a6a2e", "pattern": "mottle", "cell": 0.8},
			{"name": "foot_b", "parent": "leg_b", "shape": "sphere", "size": [2.0, 0.9, 1.9], "at": [0.4, -5.8, 0], "color": "#7ab06a", "accent": "#3a6a2e"},
			{"name": "neck", "shape": "limb", "size": [2.0, 1.8, 3.6], "at": [8, 8.4, 0], "rot": [0, 0, 115], "color": "#7ab06a", "accent": "#3a6a2e", "pattern": "bands", "cell": 0.6},
			{"name": "head", "shape": "sphere", "size": [3.6, 3.0, 3.0], "at": [11, 10.6, 0], "color": "#7ab06a", "accent": "#3a6a2e", "pattern": "mottle", "cell": 1.0},
			{"name": "smile", "parent": "head", "shape": "box", "size": [0.4, 0.3, 3.0], "at": [3.2, -1.0, 0], "color": "#2a4a22"},
			{"name": "tail1", "shape": "cone", "size": [0.8, 2.0, 0.8], "at": [-10.8, 7.6, 0], "rot": [0, 0, 100], "color": "#7ab06a", "accent": "#3a6a2e"},
		],
		"anims": {
			"run": [["leg_f", "rz", 0.0, 26.0, 2.6, 0.0, 0.5], ["leg_b", "rz", 0.0, 26.0, 2.6, 0.5, 0.5], ["root", "py", 0.0, 0.5, 4.0, 0.0], ["head", "rz", 6.0, 0.0, 1.0, 0.0]],
			"jump": [["leg_f", "rz", -25.0, 0.0, 1.0, 0.0], ["leg_b", "rz", 25.0, 0.0, 1.0, 0.0], ["head", "rz", 10.0, 0.0, 1.0, 0.0]],
			"swim": [["leg_f", "rx", 0.0, 34.0, 1.6, 0.0, 0.5], ["leg_b", "rx", 0.0, 28.0, 1.6, 0.5, 0.5], ["root", "py", 0.0, 0.5, 0.8, 0.0], ["head", "rz", 4.0, 3.0, 0.8, 0.0]],
			"idle": [["head", "rz", 0.0, 5.0, 0.4, 0.0], ["neck", "rz", 0.0, 3.0, 0.4, 0.0], ["body", "sy", 0.0, 0.015, 0.5, 0.0], ["tail1", "ry", 0.0, 12.0, 0.8, 0.0]],
			"walk": [["leg_f", "rz", 0.0, 18.0, 1.4, 0.0, 0.5], ["leg_b", "rz", 0.0, 18.0, 1.4, 0.5, 0.5], ["root", "py", 0.0, 0.3, 2.8, 0.0]],
		},
	},
	"mount_camel": {
		"eyes": [{"parent": "head", "at": [1.4, 0.7, 1.5], "size": 0.65, "white": "#1f1420", "pupil": false}],
		"saddle": [-0.5, 16.4, 0],
		"parts": [
			{"name": "body", "shape": "sphere", "size": [9.0, 4.0, 4.8], "at": [-1, 11.4, 0], "color": "#c89a5a", "accent": "#8a6436", "pattern": "grain", "cell": 1.6, "amount": 0.35},
			{"name": "hump1", "shape": "sphere", "size": [3.6, 3.4, 3.4], "at": [-4, 14.6, 0], "color": "#c89a5a", "accent": "#8a6436", "pattern": "grain", "cell": 1.0, "amount": 0.35},
			{"name": "hump2", "shape": "sphere", "size": [3.6, 3.4, 3.4], "at": [3, 14.6, 0], "color": "#c89a5a", "accent": "#8a6436", "pattern": "grain", "cell": 1.0, "amount": 0.35},
			{"name": "leg_f", "shape": "limb", "size": [1.1, 0.8, 9.0], "at": [5.6, 9.6, 2.8], "mirror": true, "color": "#c89a5a", "accent": "#8a6436", "pattern": "grain", "cell": 0.8},
			{"name": "knee_f", "parent": "leg_f", "shape": "sphere", "size": [1.2, 1.2, 1.2], "at": [0, -4.6, 0], "color": "#b8884a", "accent": "#8a6436"},
			{"name": "foot_f", "parent": "leg_f", "shape": "sphere", "size": [1.6, 0.7, 1.5], "at": [0.3, -9.0, 0], "color": "#8a6436", "accent": "#5a3e1e"},
			{"name": "leg_b", "shape": "limb", "size": [1.1, 0.8, 9.0], "at": [-6.4, 9.6, 2.8], "mirror": true, "color": "#c89a5a", "accent": "#8a6436", "pattern": "grain", "cell": 0.8},
			{"name": "knee_b", "parent": "leg_b", "shape": "sphere", "size": [1.2, 1.2, 1.2], "at": [0, -4.6, 0], "color": "#b8884a", "accent": "#8a6436"},
			{"name": "foot_b", "parent": "leg_b", "shape": "sphere", "size": [1.6, 0.7, 1.5], "at": [0.3, -9.0, 0], "color": "#8a6436", "accent": "#5a3e1e"},
			{"name": "neck", "shape": "limb", "size": [2.4, 2.0, 5.4], "at": [7, 11.6, 0], "rot": [0, 0, 145], "color": "#c89a5a", "accent": "#8a6436", "pattern": "grain", "cell": 1.0},
			{"name": "neck2", "parent": "neck", "shape": "limb", "size": [2.0, 1.8, 3.6], "at": [0, -5.2, 0], "rot": [0, 0, -35], "color": "#c89a5a", "accent": "#8a6436", "pattern": "grain", "cell": 1.0},
			{"name": "head", "shape": "sphere", "size": [2.6, 1.9, 2.1], "at": [13.6, 17.2, 0], "color": "#c89a5a", "accent": "#8a6436", "pattern": "mottle", "cell": 0.8},
			{"name": "snout", "parent": "head", "shape": "sphere", "size": [1.6, 1.4, 1.7], "at": [2.0, -0.6, 0], "color": "#d8b07a", "accent": "#8a6436"},
			{"name": "ear", "parent": "head", "shape": "sphere", "size": [0.5, 0.9, 0.6], "at": [-1.0, 1.6, 1.3], "mirror": true, "color": "#c89a5a", "accent": "#8a6436"},
			{"name": "blanket", "shape": "sphere", "size": [3.0, 1.0, 4.4], "at": [-0.5, 15.6, 0], "color": "#4a7ac8", "accent": "#2a4a8a", "pattern": "bands", "cell": 0.7, "amount": 0.4},
			{"name": "tassel", "shape": "sphere", "size": [0.55, 0.7, 0.55], "at": [-0.5, 13.0, 4.8], "mirror": true, "color": "#f2c84b", "accent": "#9a6410"},
			{"name": "tail1", "shape": "limb", "size": [0.4, 0.3, 4.0], "at": [-10, 12.4, 0], "rot": [0, 0, -20], "color": "#8a6436"},
			{"name": "tail_tuft", "parent": "tail1", "shape": "sphere", "size": [0.8, 1.2, 0.8], "at": [0, -4.2, 0], "color": "#5a3e1e", "accent": "#3a2810"},
		],
		"anims": {
			"run": [["leg_f", "rz", 0.0, 32.0, 3.2, 0.0, 0.5], ["leg_b", "rz", 0.0, 32.0, 3.2, 0.5, 0.5], ["root", "py", 0.0, 1.0, 5.0, 0.0], ["neck", "rz", 0.0, 10.0, 5.0, 0.0], ["root", "rz", -4.0, 0.0, 1.0, 0.0]],
			"jump": [["leg_f", "rz", -36.0, 0.0, 1.0, 0.0], ["leg_b", "rz", 34.0, 0.0, 1.0, 0.0], ["neck", "rz", 12.0, 0.0, 1.0, 0.0]],
			"idle": [["neck", "rz", 0.0, 3.0, 0.35, 0.0], ["head", "rz", 0.0, 6.0, 0.35, 0.15], ["tail1", "ry", 0.0, 14.0, 0.8, 0.0], ["body", "sy", 0.0, 0.02, 0.6, 0.0],
				["tassel", "rx", 0.0, 10.0, 0.6, 0.0]],
			"walk": [["leg_f", "rz", 0.0, 20.0, 1.6, 0.0, 0.5], ["leg_b", "rz", 0.0, 20.0, 1.6, 0.5, 0.5], ["root", "py", 0.0, 0.6, 3.2, 0.0], ["neck", "rz", 0.0, 6.0, 3.2, 0.0]],
		},
	},
	"mount_saucer": {
		"eyes": [{"parent": "pilot", "at": [1.8, 0.4, 0.8], "size": 0.7, "white": "#1f1420", "pupil": false}],
		"parts": [
			{"name": "hull", "shape": "sphere", "size": [13.4, 3.0, 13.4], "at": [0, 10.8, 0], "color": "#8a92a6", "metal": true, "accent": "#4a4f66", "pattern": "bands", "cell": 1.6, "amount": 0.35},
			{"name": "rim", "shape": "ring", "size": [13.2, 0.7, 13.2], "at": [0, 10.8, 0], "color": "#6a7086", "metal": true, "accent": "#3a3f56"},
			{"name": "collar", "shape": "ring", "size": [5.6, 0.5, 5.6], "at": [0, 13.4, 0], "color": "#c8ccd8", "metal": true, "accent": "#6a7086"},
			{"name": "pilot", "shape": "sphere", "size": [2.2, 2.2, 2.2], "at": [0, 14.6, 0], "color": "#8fe06a", "accent": "#4a8a3a", "pattern": "mottle", "cell": 0.8},
			{"name": "pilot_ant", "parent": "pilot", "shape": "limb", "size": [0.2, 0.15, 1.8], "at": [0, 1.8, 0], "rot": [180, 0, 0], "color": "#4a8a3a"},
			{"name": "pilot_ball", "parent": "pilot", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [0, 3.8, 0], "color": "#f2c84b", "glow": true},
			{"name": "dome", "shape": "sphere", "size": [5.6, 4.4, 5.6], "at": [0, 13.6, 0], "color": "#9fe8c8", "glass": true},
			{"name": "lightring", "shape": "ring", "size": [12.2, 0.25, 12.2], "at": [0, 10.0, 0], "color": "#4a4f66", "metal": true},
			{"name": "light1", "parent": "lightring", "shape": "sphere", "size": [0.9, 0.7, 0.9], "at": [11.46, 0, 4.75], "mirror": true, "color": "#f2c84b", "glow": true},
			{"name": "light2", "parent": "lightring", "shape": "sphere", "size": [0.9, 0.7, 0.9], "at": [4.75, 0, 11.46], "mirror": true, "color": "#8fff6a", "glow": true},
			{"name": "light3", "parent": "lightring", "shape": "sphere", "size": [0.9, 0.7, 0.9], "at": [-4.75, 0, 11.46], "mirror": true, "color": "#f2c84b", "glow": true},
			{"name": "light4", "parent": "lightring", "shape": "sphere", "size": [0.9, 0.7, 0.9], "at": [-11.46, 0, 4.75], "mirror": true, "color": "#8fff6a", "glow": true},
			{"name": "engine", "shape": "cyl", "size": [4.0, 1.2, 4.0], "at": [0, 7.6, 0], "color": "#5a6078", "metal": true, "accent": "#2a3048", "pattern": "bands", "cell": 0.5},
			{"name": "engine_glow", "shape": "sphere", "size": [3.0, 0.8, 3.0], "at": [0, 6.8, 0], "color": "#8fff6a", "glow": true},
		],
		"anims": {
			"walk": [["root", "py", 2.0, 0.9, 0.8, 0.0], ["root", "rz", -7.0, 2.0, 0.8, 0.0], ["lightring", "ry", 0.0, 0.0, 0.6, 0.0, 0.0, "spin"]],
			"run": [["root", "py", 2.0, 0.6, 1.2, 0.0], ["root", "rz", -12.0, 2.0, 1.2, 0.0], ["lightring", "ry", 0.0, 0.0, 1.2, 0.0, 0.0, "spin"]],
			"flap": [["root", "py", 2.0, 1.6, 2.0, 0.0], ["root", "rx", 0.0, 6.0, 1.0, 0.0], ["lightring", "ry", 0.0, 0.0, 1.0, 0.0, 0.0, "spin"]],
			"jump": [["root", "rz", 8.0, 0.0, 1.0, 0.0], ["lightring", "ry", 0.0, 0.0, 0.8, 0.0, 0.0, "spin"]],
			"idle": [["root", "py", 2.0, 0.9, 0.6, 0.0], ["lightring", "ry", 0.0, 0.0, 0.25, 0.0, 0.0, "spin"], ["root", "rz", 0.0, 2.0, 0.3, 0.0],
				["light1", "s", 0.0, 0.25, 2.0, 0.0], ["light3", "s", 0.0, 0.25, 2.0, 0.5], ["engine_glow", "s", 0.0, 0.15, 3.0, 0.0], ["pilot", "ry", 0.0, 20.0, 0.25, 0.0]],
		},
	},
	# ---------------------------------------------------------------- guides (20x28) and the helper (20x26)
	"guide_green": {
		"eyes": [{"parent": "head", "at": [3.1, 0.6, 1.4], "size": 0.7, "white": "#1f1420", "pupil": false}],
		"parts": [
			{"name": "robe", "shape": "cone", "size": [6.2, 20.0, 5.6], "at": [0, 0, 0], "color": "#3f8a4a", "accent": "#2a5a3a", "pattern": "bands", "cell": 2.4, "amount": 0.3},
			{"name": "hem", "shape": "ring", "size": [6.0, 0.55, 5.4], "at": [0, 0.7, 0], "color": "#35673d", "accent": "#1f3a24"},
			{"name": "belt", "shape": "ring", "size": [3.4, 0.45, 3.1], "at": [0, 9.6, 0], "color": "#c8a43a", "accent": "#8a6a20", "pattern": "bands", "cell": 0.4},
			{"name": "sleeve", "shape": "limb", "size": [1.7, 1.5, 5.2], "at": [0.4, 12.8, 2.6], "rot": [-32, 0, 0], "color": "#3f8a4a", "accent": "#2a5a3a", "pattern": "bands", "cell": 1.2},
			{"name": "hand", "parent": "sleeve", "shape": "sphere", "size": [1.0, 1.0, 1.0], "at": [0, -5.4, 0], "color": "#f0c8a0", "accent": "#c08870"},
			{"name": "sleeve_l", "shape": "limb", "size": [1.6, 1.4, 4.6], "at": [0.4, 12.8, -2.6], "rot": [12, 0, -18], "color": "#3f8a4a", "accent": "#2a5a3a", "pattern": "bands", "cell": 1.2},
			{"name": "hand_l", "parent": "sleeve_l", "shape": "sphere", "size": [0.95, 0.95, 0.95], "at": [0, -4.8, 0], "color": "#f0c8a0", "accent": "#c08870"},
			{"name": "staff", "shape": "cyl", "size": [0.5, 21.4, 0.5], "at": [1.0, 10.7, 5.6], "color": "#6a4a34", "accent": "#3a2a1a", "pattern": "grain", "cell": 1.5},
			{"name": "orb", "shape": "sphere", "size": [1.6, 1.6, 1.6], "at": [1.0, 22.4, 5.6], "color": "#7fe0ff", "glow": true},
			{"name": "orb_cage", "shape": "ring", "size": [1.75, 0.28, 1.75], "at": [1.0, 22.4, 5.6], "rot": [90, 0, 0], "color": "#6a4a34", "accent": "#3a2a1a"},
			{"name": "orb_cage2", "shape": "ring", "size": [1.75, 0.28, 1.75], "at": [1.0, 22.4, 5.6], "rot": [0, 0, 90], "color": "#6a4a34", "accent": "#3a2a1a"},
			{"name": "head", "shape": "sphere", "size": [3.6, 3.6, 3.8], "at": [0, 16.4, 0], "color": "#f0c8a0", "accent": "#c08870", "pattern": "mottle", "cell": 1.5, "amount": 0.2},
			{"name": "nose", "parent": "head", "shape": "sphere", "size": [1.0, 1.1, 0.9], "at": [3.6, 0, 0], "color": "#f0c8a0", "accent": "#d09070"},
			{"name": "brow", "parent": "head", "shape": "box", "size": [0.7, 0.45, 1.5], "at": [3.2, 1.6, 1.4], "rot": [8, 0, 0], "mirror": true, "color": "#ece4d4", "accent": "#b8ac98"},
			{"name": "beard", "shape": "cone", "size": [3.6, 7.0, 2.8], "at": [1.8, 15.2, 0], "rot": [180, 0, 0], "color": "#ece4d4", "accent": "#b8ac98", "pattern": "grain", "cell": 0.9, "amount": 0.5},
			{"name": "moustache", "shape": "sphere", "size": [1.0, 0.8, 2.4], "at": [3.5, 15.0, 0], "color": "#ece4d4", "accent": "#b8ac98", "pattern": "grain", "cell": 0.6},
			{"name": "mouth", "shape": "sphere", "size": [0.5, 0.6, 0.9], "at": [4.7, 14.0, 0], "color": "#3a2a2a", "only": ["talk"]},
			{"name": "brim", "shape": "cyl", "size": [6.6, 0.6, 6.0], "at": [0, 19.1, 0], "color": "#35673d", "accent": "#1f3a24", "pattern": "mottle", "cell": 2.0},
			{"name": "hat", "shape": "cone", "size": [4.2, 8.6, 4.0], "at": [0, 19.3, 0], "rot": [0, 0, 12], "color": "#3f8a4a", "accent": "#c8a43a", "pattern": "speckle", "cell": 0.8, "amount": 0.18},
			{"name": "hat_tip", "parent": "hat", "shape": "cone", "size": [1.4, 3.2, 1.4], "at": [0, 8.0, 0], "rot": [0, 0, 40], "color": "#3f8a4a", "accent": "#2a5a3a"},
			{"name": "hat_band", "shape": "cyl", "size": [4.0, 0.9, 3.8], "at": [0, 19.9, 0], "color": "#35673d", "accent": "#1f3a24"},
			{"name": "hat_star", "shape": "prism", "size": [0.4], "points": [[0, 1.4], [0.4, 0.4], [1.4, 0], [0.4, -0.4], [0, -1.4], [-0.4, -0.4], [-1.4, 0], [-0.4, 0.4]],
				"at": [2.6, 21.9, 0], "rot": [0, 90, -12], "color": "#f2c84b", "accent": "#9a6410"},
		],
		"anims": {
			"idle": [["root", "sy", 0.0, 0.012, 0.9, 0.0], ["beard", "rz", 0.0, 3.0, 0.9, 0.2], ["hat", "rz", 0.0, 2.5, 0.9, 0.4], ["orb", "s", 0.0, 0.12, 1.4, 0.0],
				["sleeve", "rx", 0.0, 2.0, 0.9, 0.0]],
			"talk": [["root", "sy", 0.0, 0.02, 1.8, 0.0], ["head", "rz", 0.0, 4.0, 3.0, 0.0], ["beard", "rx", 0.0, 4.0, 3.0, 0.0], ["orb", "s", 0.0, 0.2, 2.8, 0.0],
				["sleeve_l", "rz", -20.0, 12.0, 1.5, 0.0]],
		},
	},
	"guide_blue": {"like": "guide_green", "recolor": {"#3f8a4a": "#3f5abf", "#2a5a3a": "#2a3a80", "#35673d": "#35458f", "#1f3a24": "#1f2a5a"}},
	"guide_purple": {"like": "guide_green", "recolor": {"#3f8a4a": "#6e3a8a", "#2a5a3a": "#4a2460", "#35673d": "#562f6a", "#1f3a24": "#341a44"}},
	"guide_elder": {
		"parts": [
			{"name": "bulb", "shape": "sphere", "size": [7.2, 8.4, 7.6], "at": [0, 8.8, 0], "color": "#ece0c0", "accent": "#c8b898", "pattern": "bands", "cell": 2.4, "amount": 0.35},
			{"name": "line1", "shape": "sphere", "size": [7.4, 8.46, 0.3], "at": [0, 8.8, 0], "rot": [0, 35, 0], "color": "#a5948e"},
			{"name": "line2", "shape": "sphere", "size": [7.4, 8.46, 0.3], "at": [0, 8.8, 0], "rot": [0, -35, 0], "color": "#a5948e"},
			{"name": "tip", "shape": "cone", "size": [2.4, 3.4, 2.4], "at": [0, 15.6, 0], "color": "#ece0c0", "accent": "#c8b898", "pattern": "bands", "cell": 0.8},
			{"name": "stem1", "shape": "limb", "size": [0.6, 0.45, 4.6], "at": [0, 18.2, 0], "rot": [155, 0, 0], "color": "#4f7a3a", "accent": "#2a4a1a", "pattern": "grain", "cell": 0.8},
			{"name": "stem2", "shape": "limb", "size": [0.6, 0.45, 4.6], "at": [0, 18.2, 0], "rot": [-160, 0, 0], "color": "#4f7a3a", "accent": "#2a4a1a", "pattern": "grain", "cell": 0.8},
			{"name": "leaf1", "shape": "sphere", "size": [1.2, 0.6, 2.4], "at": [0, 22.6, -3.2], "rot": [25, 0, 0], "color": "#5f9a44", "accent": "#2f6a2a", "pattern": "bands", "cell": 0.8},
			{"name": "leaf2", "shape": "sphere", "size": [1.2, 0.6, 2.4], "at": [0, 22.4, 2.8], "rot": [-20, 0, 0], "color": "#5f9a44", "accent": "#2f6a2a", "pattern": "bands", "cell": 0.8},
			{"name": "spec", "shape": "ring", "size": [1.4, 0.22, 1.4], "at": [7.0, 12.6, 1.9], "rot": [0, 0, 90], "mirror": true, "color": "#c8a43a", "metal": true, "accent": "#8a6a20"},
			{"name": "lens", "shape": "sphere", "size": [0.2, 1.2, 1.2], "at": [7.0, 12.6, 1.9], "mirror": true, "color": "#9fe8c8", "glass": true},
			{"name": "bridge", "shape": "box", "size": [0.3, 0.3, 1.2], "at": [7.3, 12.8, 0], "color": "#c8a43a", "metal": true},
			{"name": "lid", "shape": "box", "size": [0.3, 0.25, 1.3], "at": [6.2, 12.6, 1.9], "rot": [-12, 0, 0], "mirror": true, "color": "#1f1420"},
			{"name": "brow", "shape": "sphere", "size": [0.6, 0.5, 1.4], "at": [6.0, 13.9, 2.0], "mirror": true, "color": "#ece4d4", "accent": "#b8ac98", "pattern": "grain", "cell": 0.4},
			{"name": "beard", "shape": "cone", "size": [2.6, 6.0, 1.9], "at": [5.8, 9.6, 0], "rot": [180, 0, 0], "color": "#ece4d4", "accent": "#b8ac98", "pattern": "grain", "cell": 0.7, "amount": 0.5},
			{"name": "mouth", "shape": "sphere", "size": [0.5, 0.5, 0.9], "at": [7.0, 10.3, 0], "color": "#3a2a2a", "only": ["talk"]},
		],
		"anims": {
			"idle": [["root", "sy", 0.0, 0.02, 0.6, 0.0], ["stem1", "rx", 0.0, 6.0, 0.6, 0.0], ["stem2", "rx", 0.0, 6.0, 0.6, 0.3], ["leaf1", "rx", 0.0, 8.0, 0.6, 0.1],
				["leaf2", "rx", 0.0, 8.0, 0.6, 0.4], ["beard", "rz", 0.0, 3.0, 0.6, 0.0]],
			"talk": [["root", "sy", 0.0, 0.03, 2.0, 0.0], ["root", "rz", 0.0, 3.0, 1.5, 0.0], ["beard", "rx", 0.0, 5.0, 3.0, 0.0], ["stem1", "rx", 0.0, 8.0, 1.5, 0.0]],
		},
	},
	"guide_mole": {
		"parts": [
			{"name": "body", "shape": "sphere", "size": [7.0, 8.0, 7.2], "at": [0, 8.2, 0], "color": "#7a6858", "accent": "#4a3a30", "pattern": "speckle", "cell": 0.9, "amount": 0.35},
			{"name": "belly", "shape": "sphere", "size": [3.6, 5.0, 4.4], "at": [3.8, 6.6, 0], "color": "#b8a088", "accent": "#8a7058", "pattern": "speckle", "cell": 0.6, "amount": 0.3},
			{"name": "helmet", "shape": "sphere", "size": [6.2, 3.4, 6.4], "at": [0, 15.6, 0], "color": "#f2c84b", "metal": true, "accent": "#a87a20", "pattern": "bands", "cell": 1.2, "amount": 0.25},
			{"name": "helmet_brim", "shape": "ring", "size": [6.0, 0.5, 6.2], "at": [0, 14.4, 0], "color": "#d8a830", "metal": true, "accent": "#8a6a20"},
			{"name": "lamp", "shape": "cyl", "size": [1.4, 1.2, 1.4], "at": [5.6, 16.8, 0], "rot": [0, 0, 90], "color": "#5a6078", "metal": true, "accent": "#2a3048"},
			{"name": "lamp_lens", "shape": "sphere", "size": [0.5, 1.1, 1.1], "at": [6.3, 16.8, 0], "color": "#fff1c8", "glow": true},
			{"name": "nose", "shape": "sphere", "size": [1.6, 1.2, 1.6], "at": [6.6, 12.2, 0], "color": "#e3a0b4", "accent": "#b06a84", "pattern": "mottle", "cell": 0.5},
			{"name": "whisk1", "shape": "limb", "size": [0.1, 0.07, 2.4], "at": [6.8, 11.8, 1.2], "rot": [-80, 0, 0], "mirror": true, "color": "#1f1420"},
			{"name": "whisk2", "shape": "limb", "size": [0.1, 0.07, 2.2], "at": [6.8, 11.5, 1.2], "rot": [-100, 0, 0], "mirror": true, "color": "#1f1420"},
			{"name": "squint", "shape": "box", "size": [0.3, 0.3, 1.6], "at": [6.0, 13.6, 2.0], "rot": [12, 0, 0], "mirror": true, "color": "#1f1420"},
			{"name": "hand", "shape": "sphere", "size": [1.6, 1.2, 1.4], "at": [4.6, 7.4, 4.8], "mirror": true, "color": "#e3a0b4", "accent": "#b06a84"},
			{"name": "claw", "parent": "hand", "shape": "cone", "size": [0.3, 1.0, 0.3], "at": [1.4, -0.4, 0], "rot": [0, 0, -110], "color": "#ece4d4"},
			{"name": "foot", "shape": "sphere", "size": [2.0, 0.8, 1.6], "at": [2, 0.6, 3.2], "mirror": true, "color": "#e3a0b4", "accent": "#b06a84"},
			{"name": "mouth", "shape": "sphere", "size": [0.5, 0.5, 0.9], "at": [6.9, 10.4, 0], "color": "#3a2a2a", "only": ["talk"]},
		],
		"anims": {
			"idle": [["root", "sy", 0.0, 0.02, 0.7, 0.0], ["nose", "s", 0.0, 0.08, 1.4, 0.0], ["hand", "rx", 0.0, 6.0, 0.7, 0.0], ["lamp_lens", "s", 0.0, 0.1, 1.0, 0.0]],
			"talk": [["root", "sy", 0.0, 0.035, 2.0, 0.0], ["nose", "s", 0.0, 0.12, 3.0, 0.0], ["hand", "rx", 0.0, 14.0, 1.5, 0.0, 0.5]],
		},
	},
	"guide_owl": {
		"eyes": [{"parent": "root", "at": [7.0, 15.0, 3.0], "size": 1.3, "white": "#1f1420", "pupil": false}],
		"parts": [
			{"name": "body", "shape": "sphere", "size": [7.6, 10.0, 7.6], "at": [0, 10.2, 0], "color": "#a8784a", "accent": "#6a4a2a", "pattern": "scales", "cell": 1.6, "amount": 0.45},
			{"name": "belly", "shape": "sphere", "size": [4.4, 6.0, 5.0], "at": [4.0, 7.6, 0], "color": "#e6c898", "accent": "#c8a070", "pattern": "scales", "cell": 1.0, "amount": 0.4},
			{"name": "tuft", "shape": "cone", "size": [1.6, 4.8, 1.2], "at": [0, 17.2, 3.4], "rot": [30, 0, 0], "mirror": true, "color": "#a8784a", "accent": "#6a4a2a", "pattern": "grain", "cell": 0.6},
			{"name": "disc", "shape": "sphere", "size": [1.2, 2.6, 2.6], "at": [6.0, 15.0, 3.0], "mirror": true, "color": "#ece4d4", "accent": "#c8bca8", "pattern": "bands", "cell": 0.5, "amount": 0.25},
			{"name": "iris", "shape": "sphere", "size": [0.3, 1.65, 1.65], "at": [6.95, 15.0, 3.0], "mirror": true, "color": "#f2a83a", "accent": "#b06a1a"},
			{"name": "beak", "shape": "cone", "size": [0.9, 2.2, 0.9], "at": [7.0, 12.4, 0], "rot": [0, 0, -105], "color": "#f2c84b", "accent": "#9a6410"},
			{"name": "wing", "shape": "sphere", "size": [2.0, 6.0, 1.4], "at": [-0.6, 9.6, 7.0], "rot": [-8, 0, 0], "mirror": true, "color": "#a8784a", "accent": "#5a3a1a", "pattern": "scales", "cell": 1.2, "amount": 0.5},
			{"name": "foot", "shape": "sphere", "size": [1.2, 0.6, 1.0], "at": [3.4, 0.5, 2.4], "mirror": true, "color": "#f2c84b", "accent": "#9a6410"},
		],
		"anims": {
			"idle": [["root", "sy", 0.0, 0.02, 0.6, 0.0], ["tuft", "rx", 0.0, 5.0, 0.6, 0.0], ["eye", "sy", 0.0, -0.06, 0.6, 0.0], ["wing", "rx", 0.0, 3.0, 0.6, 0.0]],
			"talk": [["root", "rz", 0.0, 4.0, 1.5, 0.0], ["root", "sy", 0.0, 0.03, 3.0, 0.0], ["wing", "rx", -6.0, 10.0, 3.0, 0.0], ["beak", "rz", 0.0, 6.0, 3.0, 0.0]],
		},
	},
	"guide_wisp": {
		"eyes": [{"parent": "body", "at": [6.2, 1.6, 2.2], "size": 1.0, "white": "#1f1420", "pupil": false}],
		"parts": [
			{"name": "body", "shape": "sphere", "size": [7.0, 7.4, 7.0], "at": [0, 14.0, 0], "color": "#e6f0ff", "accent": "#a8c0e8", "pattern": "mottle", "cell": 3.0, "amount": 0.25},
			{"name": "skirt", "shape": "cone", "size": [7.0, 9.0, 7.0], "at": [0, 13.0, 0], "rot": [180, 0, 0], "color": "#e6f0ff", "accent": "#a8c0e8", "pattern": "mottle", "cell": 2.4, "amount": 0.25},
			{"name": "hem_f", "shape": "limb", "size": [1.8, 0.6, 4.2], "at": [5.0, 6.0, 0], "rot": [0, 0, 20], "color": "#e6f0ff", "accent": "#a8c0e8"},
			{"name": "hem_b", "shape": "limb", "size": [1.8, 0.6, 4.2], "at": [-5.0, 6.0, 0], "rot": [0, 0, -20], "color": "#e6f0ff", "accent": "#a8c0e8"},
			{"name": "hem_s", "shape": "limb", "size": [1.8, 0.6, 4.2], "at": [0, 6.0, 5.0], "rot": [-20, 0, 0], "mirror": true, "color": "#e6f0ff", "accent": "#a8c0e8"},
			{"name": "blush", "parent": "body", "shape": "sphere", "size": [0.4, 0.6, 1.1], "at": [6.3, -0.4, 3.4], "mirror": true, "color": "#ffb0d0", "accent": "#e080a8"},
			{"name": "stem", "shape": "limb", "size": [0.5, 0.4, 3.4], "at": [0, 20.8, 0], "rot": [180, 0, -10], "color": "#4f7a3a", "accent": "#2a4a1a"},
			{"name": "flower", "shape": "sphere", "size": [1.6, 1.3, 1.6], "at": [0.8, 24.6, 0], "color": "#ff9ad8", "accent": "#c85a98", "pattern": "mottle", "cell": 0.5},
			{"name": "flower_mid", "parent": "flower", "shape": "sphere", "size": [0.6, 0.6, 0.6], "at": [0.9, 0.5, 0], "color": "#f2c84b", "accent": "#9a6410"},
			{"name": "orbit", "shape": "sphere", "size": [0.5, 0.5, 0.5], "at": [0, 14.0, 0], "color": "#e6f0ff"},
			{"name": "mote1", "parent": "orbit", "shape": "sphere", "size": [0.7, 0.7, 0.7], "at": [0, 2.0, 9.0], "color": "#bfe8ff", "glow": true},
			{"name": "mote2", "parent": "orbit", "shape": "sphere", "size": [0.5, 0.5, 0.5], "at": [0, -3.0, -9.0], "color": "#bfe8ff", "glow": true},
			{"name": "mouth", "parent": "body", "shape": "sphere", "size": [0.5, 0.6, 0.9], "at": [6.6, -1.2, 0], "color": "#3a2a4a", "only": ["talk"]},
		],
		"anims": {
			"idle": [["root", "py", 1.2, 0.8, 0.8, 0.0], ["hem_f", "rz", 0.0, 8.0, 0.8, 0.0], ["hem_b", "rz", 0.0, 8.0, 0.8, 0.3], ["hem_s", "rx", 0.0, 8.0, 0.8, 0.15, 0.5],
				["flower", "rz", 0.0, 8.0, 0.6, 0.0], ["orbit", "ry", 0.0, 0.0, 0.3, 0.0, 0.0, "spin"]],
			"talk": [["root", "py", 1.6, 1.0, 1.6, 0.0], ["root", "rz", 0.0, 4.0, 1.6, 0.0], ["orbit", "ry", 0.0, 0.0, 0.6, 0.0, 0.0, "spin"], ["flower", "rz", 0.0, 12.0, 1.6, 0.0]],
		},
	},
	"guide_knight": {
		"parts": [
			{"name": "tunic", "shape": "cone", "size": [5.6, 22.0, 5.0], "at": [0, 0, 0], "color": "#3a5a9a", "accent": "#2a3a6a", "pattern": "bands", "cell": 1.4, "amount": 0.3},
			{"name": "belt", "shape": "ring", "size": [4.0, 0.5, 3.6], "at": [0, 9.4, 0], "color": "#5a3a2a", "accent": "#2a1a10"},
			{"name": "buckle", "shape": "box", "size": [0.5, 1.0, 1.2], "at": [4.0, 9.4, 0], "color": "#f2c84b", "metal": true, "accent": "#9a6410"},
			{"name": "emblem", "shape": "sphere", "size": [0.4, 1.4, 1.0], "at": [3.95, 6.6, 0], "color": "#f2c84b", "accent": "#9a6410"},
			{"name": "chest", "shape": "sphere", "size": [5.6, 2.4, 5.6], "at": [0, 12.0, 0], "color": "#a8acc0", "metal": true, "accent": "#6a6e84", "pattern": "bands", "cell": 1.0, "amount": 0.25},
			{"name": "gorget", "shape": "ring", "size": [3.6, 0.6, 3.6], "at": [0, 13.4, 0], "color": "#a8acc0", "metal": true, "accent": "#6a6e84"},
			{"name": "helmet", "shape": "sphere", "size": [5.0, 5.6, 5.0], "at": [0, 18.2, 0], "color": "#a8acc0", "metal": true, "accent": "#6a6e84", "pattern": "bands", "cell": 1.4, "amount": 0.2},
			{"name": "visor", "parent": "helmet", "shape": "box", "size": [0.8, 1.3, 7.0], "at": [4.7, 0.2, 0], "color": "#1f1420"},
			{"name": "visor_glow", "parent": "helmet", "shape": "box", "size": [0.3, 0.4, 5.0], "at": [5.0, 0.2, 0], "color": "#7fe0ff", "glow": true, "only": ["talk"]},
			{"name": "visor_ridge", "parent": "helmet", "shape": "box", "size": [0.6, 0.5, 7.4], "at": [4.8, 1.2, 0], "color": "#c8ccd8", "metal": true},
			{"name": "plume1", "parent": "helmet", "shape": "limb", "size": [1.4, 1.0, 3.6], "at": [0, 5.2, 0], "rot": [0, 0, -150], "color": "#4a7ac8", "accent": "#2a4a8a", "pattern": "grain", "cell": 0.5},
			{"name": "plume2", "parent": "plume1", "shape": "limb", "size": [1.0, 0.5, 3.4], "at": [0, -3.6, 0], "rot": [0, 0, -50], "color": "#4a7ac8", "accent": "#2a4a8a", "pattern": "grain", "cell": 0.5},
			{"name": "shield", "shape": "prism", "size": [0.8], "points": [[-2.3, 11.4], [2.3, 11.4], [2.0, 5.4], [0.15, 3.4], [-1.7, 5.4]], "at": [1.0, 0, 6.2],
				"color": "#4a7ac8", "accent": "#2a4a8a", "pattern": "bands", "cell": 1.0, "amount": 0.3},
			{"name": "shield_boss", "shape": "sphere", "size": [1.0, 1.0, 0.45], "at": [1.2, 8.2, 6.7], "color": "#f2c84b", "metal": true, "accent": "#9a6410"},
			{"name": "arm", "shape": "limb", "size": [1.4, 1.2, 5.0], "at": [0.5, 12.0, -4.4], "rot": [15, 0, -10], "color": "#a8acc0", "metal": true, "accent": "#6a6e84", "pattern": "bands", "cell": 0.8},
			{"name": "gauntlet", "parent": "arm", "shape": "sphere", "size": [1.2, 1.2, 1.2], "at": [0, -5.2, 0], "color": "#8a8ea4", "metal": true, "accent": "#5a5e74"},
		],
		"anims": {
			"idle": [["root", "sy", 0.0, 0.012, 0.6, 0.0], ["plume1", "rz", 0.0, 5.0, 0.6, 0.0], ["plume2", "rz", 0.0, 8.0, 0.6, 0.2], ["arm", "rx", 0.0, 3.0, 0.6, 0.0]],
			"talk": [["helmet", "rz", 0.0, 5.0, 3.0, 0.0], ["plume1", "rz", 0.0, 10.0, 3.0, 0.0], ["arm", "rz", -25.0, 15.0, 1.5, 0.0], ["root", "sy", 0.0, 0.02, 3.0, 0.0]],
		},
	},
	"helper": {
		"eyes": [{"parent": "head", "at": [3.5, 0.4, 1.6], "size": 0.7, "white": "#1f1420", "pupil": false}],
		"parts": [
			{"name": "leg", "shape": "limb", "size": [1.0, 0.9, 5.4], "at": [0, 5.4, 2.0], "mirror": true, "color": "#4a5a7a", "accent": "#2a3a5a", "pattern": "bands", "cell": 0.6},
			{"name": "shoe", "parent": "leg", "shape": "sphere", "size": [1.4, 0.8, 1.1], "at": [0.5, -5.4, 0], "color": "#5a3a2a", "accent": "#2a1a10"},
			{"name": "body", "shape": "sphere", "size": [4.8, 4.6, 4.8], "at": [0, 9.0, 0], "color": "#f28a2a", "accent": "#b05a1a", "pattern": "mottle", "cell": 1.2, "amount": 0.35},
			{"name": "stripe", "shape": "ring", "size": [4.7, 0.45, 4.7], "at": [0, 9.8, 0], "color": "#fff1c8", "glow": true},
			{"name": "pocket", "parent": "body", "shape": "box", "size": [0.5, 1.4, 1.6], "at": [4.5, -1.6, 1.8], "color": "#d8781a", "accent": "#8a4a10"},
			{"name": "arm", "shape": "limb", "size": [0.8, 0.7, 5.0], "at": [0, 11.8, 4.6], "rot": [10, 0, 0], "mirror": true, "color": "#f0c8a0", "accent": "#c08870"},
			{"name": "glove", "parent": "arm", "shape": "sphere", "size": [0.9, 0.9, 0.9], "at": [0, -5.2, 0], "color": "#f2c84b", "accent": "#a87a20"},
			{"name": "head", "shape": "sphere", "size": [4.0, 3.8, 4.0], "at": [0, 16.4, 0], "color": "#f0c8a0", "accent": "#c08870", "pattern": "mottle", "cell": 1.0, "amount": 0.2},
			{"name": "nose", "parent": "head", "shape": "sphere", "size": [0.6, 0.6, 0.6], "at": [3.9, -0.4, 0], "color": "#f0c8a0", "accent": "#d09070"},
			{"name": "smile", "parent": "head", "shape": "box", "size": [0.3, 0.3, 1.6], "at": [3.8, -1.6, 0], "color": "#3a2a2a", "hide": ["cheer"]},
			{"name": "cheer_mouth", "parent": "head", "shape": "sphere", "size": [0.5, 0.8, 1.1], "at": [3.7, -1.6, 0], "color": "#3a2a2a", "accent": "#c84a6a", "only": ["cheer"]},
			{"name": "hard_hat", "shape": "sphere", "size": [4.6, 2.4, 4.8], "at": [0, 18.4, 0], "color": "#f2c84b", "metal": true, "accent": "#a87a20", "pattern": "bands", "cell": 1.0, "amount": 0.25},
			{"name": "hat_brim", "shape": "cyl", "size": [5.8, 0.5, 5.6], "at": [0, 18.0, 0], "color": "#f2c84b", "metal": true, "accent": "#a87a20"},
			{"name": "hat_ridge", "shape": "box", "size": [5.0, 0.6, 1.0], "at": [0, 20.6, 0], "color": "#e0b03a", "metal": true, "accent": "#a87a20"},
		],
		"anims": {
			"idle": [["root", "sy", 0.0, 0.015, 0.8, 0.0], ["arm", "rx", 0.0, 4.0, 0.8, 0.0], ["head", "rz", 0.0, 3.0, 0.4, 0.0]],
			"cheer": [["arm", "rx", -150.0, 12.0, 3.0, 0.0], ["root", "py", 0.0, 1.2, 3.0, 0.0], ["head", "rz", 8.0, 0.0, 1.0, 0.0]],
		},
	},
	# ---------------------------------------------------------------- the caged sprout's cage (28x30) and a sign (22x22)
	"cage": {
		"parts": [
			{"name": "base", "shape": "cyl", "size": [12.4, 2.6, 12.4], "at": [0, 1.3, 0], "color": "#5a6078", "metal": true, "accent": "#2a3048", "pattern": "bands", "cell": 0.8, "amount": 0.3},
			{"name": "base_ring", "shape": "ring", "size": [12.6, 0.6, 12.6], "at": [0, 2.6, 0], "color": "#6a7088", "metal": true, "accent": "#3a4058"},
			{"name": "dome", "shape": "sphere", "size": [10.4, 3.6, 10.4], "at": [0, 24.6, 0], "color": "#5a6078", "metal": true, "accent": "#2a3048", "pattern": "bands", "cell": 1.0, "amount": 0.3},
			{"name": "top_ring", "shape": "ring", "size": [10.2, 0.6, 10.2], "at": [0, 23.2, 0], "color": "#6a7088", "metal": true, "accent": "#3a4058"},
			{"name": "mid_ring", "shape": "ring", "size": [9.6, 0.4, 9.6], "at": [0, 13.0, 0], "color": "#6a7088", "metal": true, "accent": "#3a4058"},
			{"name": "handle", "shape": "ring", "size": [2.4, 0.5, 2.4], "at": [0, 29.4, 0], "rot": [90, 0, 0], "color": "#5a6078", "metal": true, "accent": "#2a3048"},
			{"name": "bar1", "shape": "cyl", "size": [0.55, 21.0, 0.55], "at": [9.13, 13.0, 2.97], "mirror": true, "color": "#7a8296", "metal": true, "accent": "#4a5066", "pattern": "bands", "cell": 0.6},
			{"name": "bar2", "shape": "cyl", "size": [0.55, 21.0, 0.55], "at": [5.64, 13.0, 7.77], "mirror": true, "color": "#7a8296", "metal": true, "accent": "#4a5066", "pattern": "bands", "cell": 0.6},
			{"name": "bar3", "shape": "cyl", "size": [0.55, 21.0, 0.55], "at": [0, 13.0, 9.6], "mirror": true, "color": "#7a8296", "metal": true, "accent": "#4a5066", "pattern": "bands", "cell": 0.6},
			{"name": "bar4", "shape": "cyl", "size": [0.55, 21.0, 0.55], "at": [-5.64, 13.0, 7.77], "mirror": true, "color": "#7a8296", "metal": true, "accent": "#4a5066", "pattern": "bands", "cell": 0.6},
			{"name": "bar5", "shape": "cyl", "size": [0.55, 21.0, 0.55], "at": [-9.13, 13.0, 2.97], "mirror": true, "color": "#7a8296", "metal": true, "accent": "#4a5066", "pattern": "bands", "cell": 0.6},
			{"name": "lock", "shape": "sphere", "size": [1.4, 2.2, 2.4], "at": [10.0, 12.4, 0], "color": "#f2c84b", "metal": true, "accent": "#9a6410", "pattern": "bands", "cell": 0.5, "amount": 0.25},
			{"name": "keyhole", "shape": "box", "size": [0.4, 1.2, 0.5], "at": [11.35, 12.0, 0], "color": "#1f1420"},
		],
		"anims": {"idle": [["lock", "rx", 0.0, 4.0, 0.5, 0.0], ["handle", "rz", 0.0, 6.0, 0.4, 0.0]]},
	},
	# ---------------------------------------------------------------- treasure chests (22 wide, facing +x; the lid hinged at the back)
	"chest_wood": {
		"parts": [
			{"name": "body", "shape": "box", "size": [12.0, 8.6, 19.0], "at": [0, 4.6, 0], "color": "#9a6a3c", "accent": "#5a3a1e", "pattern": "grain", "cell": 1.4, "amount": 0.55},
			{"name": "plank1", "shape": "box", "size": [0.35, 0.45, 18.6], "at": [6.05, 3.2, 0], "color": "#4a2c16"},
			{"name": "plank2", "shape": "box", "size": [0.35, 0.45, 18.6], "at": [6.05, 6.0, 0], "color": "#4a2c16"},
			{"name": "base", "shape": "box", "size": [12.8, 1.2, 19.8], "at": [0, 0.6, 0], "color": "#6a4426", "accent": "#3a2212", "pattern": "grain", "cell": 1.0},
			{"name": "band", "shape": "box", "size": [12.6, 9.2, 1.6], "at": [0, 4.7, 6.2], "mirror": true, "color": "#8a8478", "accent": "#4a4640", "metal": true, "pattern": "bands", "cell": 0.6, "amount": 0.3},
			{"name": "rivet1", "parent": "band", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [6.4, 2.6, 0], "color": "#d8d0c0", "metal": true},
			{"name": "rivet2", "parent": "band", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [6.4, -2.6, 0], "color": "#d8d0c0", "metal": true},
			{"name": "corner", "shape": "box", "size": [1.4, 9.0, 1.4], "at": [5.8, 4.6, 9.2], "mirror": true, "color": "#7a7468", "accent": "#3a3630", "metal": true},
			{"name": "lid", "shape": "sphere", "size": [0.6, 0.6, 0.6], "at": [-6.0, 9.0, 0], "color": "#7a7468", "metal": true},
			{"name": "lid_top", "parent": "lid", "shape": "cyl", "size": [6.3, 19.0, 4.4], "at": [6.0, 0.0, 0], "rot": [90, 0, 0], "color": "#a8743f", "accent": "#5a3a1e", "pattern": "grain", "cell": 1.4, "amount": 0.55},
			{"name": "lid_band", "parent": "lid", "shape": "cyl", "size": [6.6, 1.7, 4.7], "at": [6.0, 0.0, 6.2], "rot": [90, 0, 0], "mirror": true, "color": "#8a8478", "accent": "#4a4640", "metal": true},
			{"name": "lid_rim", "parent": "lid", "shape": "box", "size": [12.6, 0.9, 19.6], "at": [6.0, 0.3, 0], "color": "#6a4426", "accent": "#3a2212", "pattern": "grain", "cell": 1.0},
			{"name": "lock", "shape": "box", "size": [1.0, 3.6, 3.2], "at": [6.4, 8.2, 0], "color": "#f2c84b", "accent": "#9a6410", "metal": true, "pattern": "bands", "cell": 0.5, "amount": 0.25},
			{"name": "keyhole", "shape": "box", "size": [0.4, 1.3, 0.6], "at": [6.95, 7.8, 0], "color": "#1f1420"},
			{"name": "hasp", "parent": "lid", "shape": "box", "size": [0.8, 2.6, 2.2], "at": [12.5, -0.6, 0], "color": "#e0b43a", "accent": "#8a5a10", "metal": true},
		],
		"anims": {
			"idle": [["lock", "rx", 0.0, 3.0, 0.5, 0.0], ["lid", "rz", 0.0, 1.5, 0.35, 0.0]],
			"open": [["lid", "rz", 0.0, 105.0, 2.2, 0.0, 0.0, "r"], ["root", "sy", 0.0, 0.06, 4.0, 0.0]],
			"opened": [["lid", "rz", 105.0, 0.0, 1.0, 0.0]],
		},
	},
	"chest_iron": {
		"like": "chest_wood",
		"recolor": {"#9a6a3c": "#6a7084", "#a8743f": "#747a90", "#5a3a1e": "#2e3244", "#6a4426": "#4a4e60", "#3a2212": "#22242e",
			"#4a2c16": "#2a2c38", "#8a8478": "#3a3e4c", "#7a7468": "#2e323e", "#4a4640": "#16181e", "#f2c84b": "#c8ccd8", "#9a6410": "#6a6e7c",
			"#e0b43a": "#a8acb8", "#8a5a10": "#5a5e6a"},
		"extra": [
			{"name": "rivet3", "parent": "body", "shape": "sphere", "size": [0.5, 0.5, 0.5], "at": [6.1, 2.0, 3.0], "mirror": true, "color": "#d8dce8", "metal": true},
			{"name": "rivet4", "parent": "body", "shape": "sphere", "size": [0.5, 0.5, 0.5], "at": [6.1, -2.0, 3.0], "mirror": true, "color": "#d8dce8", "metal": true},
		],
	},
	"chest_gold": {
		"like": "chest_wood",
		"recolor": {"#9a6a3c": "#7a2a3a", "#a8743f": "#8a3242", "#5a3a1e": "#3a1020", "#6a4426": "#c8962a", "#3a2212": "#7a5210",
			"#4a2c16": "#4a1424", "#8a8478": "#e8b830", "#7a7468": "#f2c84b", "#4a4640": "#9a6a10"},
		"extra": [
			{"name": "gem", "parent": "lid", "shape": "sphere", "size": [1.0, 1.6, 1.6], "at": [10.6, 3.2, 0], "color": "#4ad0ff", "accent": "#1a5aa0", "glow": true},
			{"name": "gem_s", "parent": "lid", "shape": "sphere", "size": [0.7, 1.0, 1.0], "at": [10.0, 3.0, 3.6], "mirror": true, "color": "#ff4a6a", "accent": "#8a1a30", "glow": true},
		],
	},
	"chest_crystal": {
		"like": "chest_wood",
		"recolor": {"#9a6a3c": "#7ac8f0", "#a8743f": "#8ad8ff", "#5a3a1e": "#2a6aa0", "#6a4426": "#5a5ab8", "#3a2212": "#2a2a6a",
			"#4a2c16": "#3a7ab0", "#8a8478": "#e8e4ff", "#7a7468": "#c8c0f0", "#4a4640": "#6a62a0", "#f2c84b": "#ff8ad8", "#9a6410": "#a03a8a"},
		"extra": [
			{"name": "shard1", "parent": "lid", "shape": "cone", "size": [1.2, 3.4, 1.2], "at": [6.0, 3.6, -3.0], "rot": [0, 0, 12], "color": "#c8f4ff", "accent": "#5ab0e0", "glow": true},
			{"name": "shard2", "parent": "lid", "shape": "cone", "size": [1.0, 2.6, 1.0], "at": [5.0, 3.4, 2.6], "rot": [0, 0, -10], "color": "#f0c8ff", "accent": "#a05ad0", "glow": true},
			{"name": "core", "shape": "sphere", "size": [2.6, 2.6, 2.6], "at": [6.2, 4.4, 0], "color": "#e8fcff", "accent": "#5ac8f0", "glow": true},
		],
	},
	"sign": {
		"parts": [
			{"name": "post", "shape": "cyl", "size": [1.0, 10.6, 1.0], "at": [0, 5.3, 0], "color": "#6a4a34", "accent": "#3a2a1a", "pattern": "grain", "cell": 1.2},
			{"name": "board", "shape": "box", "size": [1.4, 10.2, 18.4], "at": [0, 13.4, 0], "color": "#8a5a34", "accent": "#5a3420", "pattern": "grain", "cell": 1.6, "amount": 0.55},
			{"name": "line1", "shape": "box", "size": [0.3, 0.55, 11.6], "at": [0.75, 14.8, 0], "color": "#4a2a14"},
			{"name": "line2", "shape": "box", "size": [0.3, 0.55, 9.6], "at": [0.75, 12.0, -1.0], "color": "#4a2a14"},
			{"name": "nail_t", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [0.75, 17.6, 8.0], "mirror": true, "color": "#a8acc0", "metal": true},
			{"name": "nail_b", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [0.75, 9.2, 8.0], "mirror": true, "color": "#a8acc0", "metal": true},
			{"name": "grass1", "shape": "cone", "size": [0.5, 1.8, 0.5], "at": [0.8, 0, 1.2], "rot": [-15, 0, -10], "color": "#5fae44", "accent": "#2f6a2a"},
			{"name": "grass2", "shape": "cone", "size": [0.5, 1.4, 0.5], "at": [-0.6, 0, -1.4], "rot": [18, 0, 8], "color": "#4c9a38", "accent": "#2f6a2a"},
			{"name": "grass3", "shape": "cone", "size": [0.45, 1.6, 0.45], "at": [1.2, 0, -0.8], "rot": [10, 0, -18], "color": "#5fae44", "accent": "#2f6a2a"},
		],
		"anims": {"idle": [["grass1", "rx", 0.0, 6.0, 0.7, 0.0], ["grass2", "rx", 0.0, 6.0, 0.7, 0.3], ["grass3", "rz", 0.0, 6.0, 0.7, 0.6]]},
	},
	# ---------------------------------------------------------------- level pieces on the map (80 = a cell; facing +x)
	"spring": {
		"parts": [
			{"name": "base", "shape": "cyl", "size": [13.0, 3.0, 13.0], "at": [0, 1.5, 0], "color": "#5a6078", "accent": "#2a3048", "metal": true, "pattern": "bands", "cell": 1.0, "amount": 0.3},
			{"name": "coil", "shape": "sphere", "size": [0.5, 0.5, 0.5], "at": [0, 3.0, 0], "color": "#5a6078"},
			{"name": "c1", "parent": "coil", "shape": "ring", "size": [8.5, 1.3, 8.5], "at": [0, 2.0, 0], "color": "#c8ccd8", "accent": "#6a6e7c", "metal": true},
			{"name": "c2", "parent": "coil", "shape": "ring", "size": [8.0, 1.3, 8.0], "at": [0, 5.2, 0], "color": "#c8ccd8", "accent": "#6a6e7c", "metal": true},
			{"name": "c3", "parent": "coil", "shape": "ring", "size": [8.5, 1.3, 8.5], "at": [0, 8.4, 0], "color": "#c8ccd8", "accent": "#6a6e7c", "metal": true},
			{"name": "c4", "parent": "coil", "shape": "ring", "size": [8.0, 1.3, 8.0], "at": [0, 11.6, 0], "color": "#c8ccd8", "accent": "#6a6e7c", "metal": true},
			{"name": "pad", "parent": "coil", "shape": "cyl", "size": [13.0, 3.4, 13.0], "at": [0, 15.0, 0], "color": "#e8483a", "accent": "#8a1a20", "pattern": "bands", "cell": 1.2, "amount": 0.3},
			{"name": "pad_top", "parent": "coil", "shape": "sphere", "size": [11.0, 1.6, 11.0], "at": [0, 16.8, 0], "color": "#ff6a4a", "accent": "#a02a24"},
			{"name": "pad_ring", "parent": "coil", "shape": "ring", "size": [13.0, 0.7, 13.0], "at": [0, 16.6, 0], "color": "#f2c84b", "accent": "#9a6410", "metal": true},
		],
		"anims": {"idle": [["coil", "sy", 0.0, 0.03, 0.8, 0.0]],
			"boing": [["coil", "sy", 0.0, 0.32, 6.0, 0.0], ["pad", "rx", 0.0, 4.0, 6.0, 0.2]]},
	},
	"power_1up": {  # the 1-UP as a power-up icon: a crystal heart, faceted, with a glint (its sprite's)
		"parts": [
			{"name": "rim", "shape": "prism", "points": [[0.0, 2.1], [0.12, 2.65], [0.84, 3.89], [2.38, 4.87], [4.36, 4.83], [6.06, 3.62], [6.72, 1.68], [6.06, -0.4], [4.36, -2.31], [2.38, -4.03], [0.84, -5.57], [0.12, -6.71], [0.0, -7.14], [-0.12, -6.71], [-0.84, -5.57], [-2.38, -4.03], [-4.36, -2.31], [-6.06, -0.4], [-6.72, 1.68], [-6.06, 3.62], [-4.36, 4.83], [-2.38, 4.87], [-0.84, 3.89], [-0.12, 2.65]], "size": [2.6], "at": [-0.6, 8.0, 0], "rot": [0, 90, 0], "color": "#b81a3a", "accent": "#6a0a1e"},
			{"name": "heart", "shape": "prism", "points": [[0.0, 1.7], [0.09, 2.15], [0.68, 3.15], [1.92, 3.95], [3.53, 3.91], [4.9, 2.93], [5.44, 1.36], [4.9, -0.32], [3.53, -1.87], [1.92, -3.27], [0.68, -4.51], [0.09, -5.43], [0.0, -5.78], [-0.09, -5.43], [-0.68, -4.51], [-1.92, -3.27], [-3.53, -1.87], [-4.9, -0.32], [-5.44, 1.36], [-4.9, 2.93], [-3.53, 3.91], [-1.92, 3.95], [-0.68, 3.15], [-0.09, 2.15]], "size": [3.2], "at": [0, 8.2, 0], "rot": [0, 90, 0], "color": "#ff4a6a", "accent": "#c81a40", "pattern": "speckle", "cell": 0.8, "amount": 0.25, "glow": true},
			{"name": "facet", "shape": "prism", "points": [[0.0, 0.8], [0.04, 1.01], [0.32, 1.48], [0.91, 1.86], [1.66, 1.84], [2.31, 1.38], [2.56, 0.64], [2.31, -0.15], [1.66, -0.88], [0.91, -1.54], [0.32, -2.12], [0.04, -2.56], [0.0, -2.72], [-0.04, -2.56], [-0.32, -2.12], [-0.91, -1.54], [-1.66, -0.88], [-2.31, -0.15], [-2.56, 0.64], [-2.31, 1.38], [-1.66, 1.84], [-0.91, 1.86], [-0.32, 1.48], [-0.04, 1.01]], "size": [3.4], "at": [0.1, 9.6, -1.6], "rot": [0, 90, 0], "color": "#ffd0dc", "glow": true},
			{"name": "spark", "shape": "star", "size": [1.6, 1.6, 1.6], "at": [1.6, 12.4, 3.6], "rot": [0, 0, 90], "color": "#ffffff", "glow": true},
			{"name": "glint0", "shape": "sphere", "size": [0.50, 0.50, 0.50], "at": [1.8, 13.2, -3.8], "color": "#fff4f8", "glow": true},
			{"name": "glint1", "shape": "sphere", "size": [0.45, 0.45, 0.45], "at": [1.8, 4.0, 4.2], "color": "#fff4f8", "glow": true},
			{"name": "glint2", "shape": "sphere", "size": [0.40, 0.40, 0.40], "at": [1.8, 6.0, -5.0], "color": "#fff4f8", "glow": true},
			{"name": "glint3", "shape": "sphere", "size": [0.55, 0.55, 0.55], "at": [1.8, 11.0, 5.2], "color": "#fff4f8", "glow": true},
			{"name": "glint4", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [1.8, 2.6, -2.2], "color": "#fff4f8", "glow": true},
			{"name": "glint5", "shape": "sphere", "size": [0.40, 0.40, 0.40], "at": [1.8, 14.4, 1.4], "color": "#fff4f8", "glow": true},
			{"name": "core", "shape": "sphere", "size": [1.6, 3.2, 3.2], "at": [0.9, 7.6, 0], "color": "#ff9ab0", "glow": true},
			{"name": "edge_l", "shape": "box", "size": [0.4, 4.2, 0.4], "at": [1.7, 9.8, -2.6], "rot": [-35, 0, 0], "color": "#ffe0e8", "glow": true},
			{"name": "edge_r", "shape": "box", "size": [0.4, 4.2, 0.4], "at": [1.7, 9.8, 2.6], "rot": [35, 0, 0], "color": "#ffe0e8", "glow": true},
			{"name": "ribbon", "shape": "ring", "size": [1.6, 0.5, 1.6], "at": [0, 1.4, 0], "color": "#f2c84b", "accent": "#9a6410", "metal": true},
		],
		"anims": {"idle": [["heart", "s", 0.0, 0.05, 1.6, 0.0], ["spark", "s", 0.0, 0.3, 2.0, 0.3]]},
	},
	"power_ankh": {  # the Ankh: a gold ankh with a blue gem where its arms cross
		"parts": [
			{"name": "loop", "shape": "ring", "size": [6.4, 1.8, 7.6], "at": [0, 12.6, 0], "rot": [0, 0, 90], "color": "#f2c84b", "accent": "#9a6410", "metal": true},
			{"name": "bar", "shape": "box", "size": [1.8, 9.4, 2.0], "at": [0, 4.4, 0], "color": "#f2c84b", "accent": "#9a6410", "pattern": "bands", "cell": 0.8, "amount": 0.25, "metal": true},
			{"name": "arms", "shape": "box", "size": [1.8, 1.9, 10.6], "at": [0, 9.0, 0], "color": "#f2c84b", "accent": "#9a6410", "pattern": "bands", "cell": 0.8, "amount": 0.25, "metal": true},
			{"name": "foot", "shape": "box", "size": [2.0, 1.0, 4.2], "at": [0, 0.2, 0], "color": "#d8a030", "accent": "#7a4a08", "metal": true},
			{"name": "gem", "shape": "sphere", "size": [1.4, 2.0, 2.0], "at": [1.0, 9.0, 0], "color": "#3ab0ff", "accent": "#145a9a", "glow": true},
			{"name": "stud", "shape": "sphere", "size": [0.9, 1.1, 1.1], "at": [0.9, 9.0, 3.9], "mirror": true, "color": "#e84a3a", "glow": true},
			{"name": "loop_in", "shape": "ring", "size": [4.4, 0.6, 5.6], "at": [0.5, 12.6, 0], "rot": [0, 0, 90], "color": "#ffe08a", "metal": true},
			{"name": "band_top", "shape": "box", "size": [2.0, 0.5, 2.2], "at": [0, 7.6, 0], "color": "#b87a18", "metal": true},
			{"name": "band_mid", "shape": "box", "size": [2.0, 0.5, 2.2], "at": [0, 4.6, 0], "color": "#b87a18", "metal": true},
			{"name": "band_low", "shape": "box", "size": [2.0, 0.5, 2.2], "at": [0, 1.6, 0], "color": "#b87a18", "metal": true},
			{"name": "cap", "shape": "box", "size": [2.0, 2.2, 0.6], "at": [0, 9.0, 5.4], "mirror": true, "color": "#d8a030", "accent": "#7a4a08", "metal": true},
			{"name": "glyph1", "shape": "box", "size": [0.4, 0.9, 0.5], "at": [0.95, 6.2, 0], "color": "#3ab0ff", "glow": true},
			{"name": "glyph2", "shape": "sphere", "size": [0.5, 0.6, 0.6], "at": [0.95, 3.2, 0], "color": "#3ab0ff", "glow": true},
			{"name": "top_gem", "shape": "sphere", "size": [0.9, 1.2, 1.2], "at": [0.6, 16.4, 0], "color": "#e84a3a", "glow": true},
		],
		"anims": {"idle": [["gem", "s", 0.0, 0.15, 1.4, 0.0]]},
	},
	"power_twin": {  # the Twin Berry: two berries on one stem, leaves on top
		"parts": [
			{"name": "b_left", "shape": "sphere", "size": [5.4, 5.6, 5.4], "at": [0, 4.6, -2.8], "color": "#c84ad8", "accent": "#6a1a7a", "pattern": "speckle", "cell": 0.7, "amount": 0.35},
			{"name": "b_right", "shape": "sphere", "size": [5.4, 5.6, 5.4], "at": [0, 4.6, 2.8], "color": "#ff6ab0", "accent": "#a01a5a", "pattern": "speckle", "cell": 0.7, "amount": 0.35},
			{"name": "shine", "shape": "sphere", "size": [0.9, 1.4, 1.0], "at": [2.4, 6.2, -1.6], "mirror": true, "color": "#ffffff", "glow": true},
			{"name": "stem_l", "shape": "cyl", "size": [0.5, 4.2, 0.5], "at": [0, 8.6, -1.4], "rot": [-28, 0, 0], "color": "#4a7a2a"},
			{"name": "stem_r", "shape": "cyl", "size": [0.5, 4.2, 0.5], "at": [0, 8.6, 1.4], "rot": [28, 0, 0], "color": "#4a7a2a"},
			{"name": "leaf", "shape": "sphere", "size": [1.0, 1.6, 4.4], "at": [0, 10.8, 1.8], "rot": [30, 0, 0], "mirror": true, "color": "#5ccf55", "accent": "#2a7a2a", "pattern": "bands", "cell": 0.5, "amount": 0.3},
			{"name": "seed_l0", "shape": "sphere", "size": [0.3, 0.45, 0.3], "at": [2.6, 3.4, -3.6], "color": "#ffe8a0"},
			{"name": "seed_l1", "shape": "sphere", "size": [0.3, 0.45, 0.3], "at": [2.6, 5.6, -1.8], "color": "#ffe8a0"},
			{"name": "seed_l2", "shape": "sphere", "size": [0.3, 0.45, 0.3], "at": [2.6, 2.8, 1.8], "color": "#ffe8a0"},
			{"name": "seed_l3", "shape": "sphere", "size": [0.3, 0.45, 0.3], "at": [2.6, 5.0, 3.8], "color": "#ffe8a0"},
			{"name": "knot", "shape": "sphere", "size": [0.9, 0.9, 0.9], "at": [0, 10.4, 0], "color": "#3a5a1a"},
			{"name": "sprig", "shape": "cone", "size": [0.5, 2.0, 0.5], "at": [0, 11.6, -0.4], "rot": [-15, 0, 0], "color": "#4a8a2a"},
			{"name": "sparkle", "shape": "star", "size": [1.4, 1.4, 1.4], "at": [1.8, 9.6, -4.4], "rot": [0, 0, 90], "color": "#ffffff", "glow": true},
		],
		"anims": {"idle": [["b_left", "sy", 0.0, 0.05, 1.5, 0.0], ["b_right", "sy", 0.0, 0.05, 1.5, 0.5]]},
	},
	"power_star": {  # the Star power-up held up by an island's item box (the rest show their gear: GearModels)
		"parts": [
			{"name": "rim", "shape": "prism", "points": [[0.00, 8.20], [-2.27, 3.12], [-7.80, 2.53], [-3.67, -1.19], [-4.82, -6.63], [-0.00, -3.85], [4.82, -6.63], [3.67, -1.19], [7.80, 2.53], [2.27, 3.12]], "size": [2.4], "at": [-0.7, 8.0, 0], "rot": [0, 90, 0], "color": "#e8901a", "accent": "#b8640c"},
			{"name": "star", "shape": "prism", "points": [[0.00, 7.00], [-1.93, 2.66], [-6.66, 2.16], [-3.13, -1.02], [-4.11, -5.66], [-0.00, -3.29], [4.11, -5.66], [3.13, -1.02], [6.66, 2.16], [1.93, 2.66]], "size": [3.0], "at": [0, 8.0, 0], "rot": [0, 90, 0], "color": "#ffd23a", "accent": "#c88a10", "glow": true},
			{"name": "heart", "shape": "prism", "points": [[0.00, 4.00], [-1.11, 1.52], [-3.80, 1.24], [-1.79, -0.58], [-2.35, -3.24], [-0.00, -1.88], [2.35, -3.24], [1.79, -0.58], [3.80, 1.24], [1.11, 1.52]], "size": [3.4], "at": [0.1, 8.2, 0], "rot": [0, 90, 0], "color": "#fff09a", "glow": true},
			{"name": "halo", "shape": "ring", "size": [8.6, 0.3, 8.6], "at": [-1.5, 8.0, 0], "rot": [0, 0, 90], "color": "#fff3b0", "glow": true},
			{"name": "eye", "shape": "box", "size": [0.9, 2.6, 0.9], "at": [1.9, 8.9, 1.2], "mirror": true, "color": "#2a1a10"},
			{"name": "glint", "shape": "sphere", "size": [0.35, 0.35, 0.35], "at": [2.4, 9.7, 1.05], "mirror": true, "color": "#ffffff"},
			{"name": "cheek", "shape": "sphere", "size": [0.3, 0.7, 0.9], "at": [1.85, 7.6, 2.4], "mirror": true, "color": "#ff8a6a"},
			{"name": "mouth", "shape": "box", "size": [0.4, 0.4, 1.2], "at": [1.95, 7.2, 0], "color": "#6a2a10"},
			{"name": "tip0", "shape": "sphere", "size": [0.8, 0.8, 0.8], "at": [1.7, 13.60, -0.00], "color": "#fffbe0", "glow": true},
			{"name": "tip1", "shape": "sphere", "size": [0.8, 0.8, 0.8], "at": [1.7, 9.73, 5.33], "color": "#fffbe0", "glow": true},
			{"name": "tip2", "shape": "sphere", "size": [0.8, 0.8, 0.8], "at": [1.7, 3.47, 3.29], "color": "#fffbe0", "glow": true},
			{"name": "tip3", "shape": "sphere", "size": [0.8, 0.8, 0.8], "at": [1.7, 3.47, -3.29], "color": "#fffbe0", "glow": true},
			{"name": "tip4", "shape": "sphere", "size": [0.8, 0.8, 0.8], "at": [1.7, 9.73, -5.33], "color": "#fffbe0", "glow": true},
		],
	},
	"bumper": {
		"parts": [
			{"name": "base", "shape": "cyl", "size": [16.0, 3.0, 16.0], "at": [0, 1.5, 0], "color": "#3a3e52", "accent": "#14161f", "metal": true},
			{"name": "body", "shape": "cyl", "size": [13.0, 12.0, 13.0], "at": [0, 9.0, 0], "color": "#d8304a", "accent": "#6a0a20", "pattern": "bands", "cell": 1.6, "amount": 0.5},
			{"name": "band", "shape": "ring", "size": [13.2, 1.2, 13.2], "at": [0, 9.0, 0], "color": "#f2c84b", "accent": "#9a6410", "glow": true},
			{"name": "cap", "shape": "sphere", "size": [12.0, 5.5, 12.0], "at": [0, 15.0, 0], "color": "#f4f0ff", "accent": "#a8a0c8", "pattern": "speckle", "cell": 1.0, "amount": 0.2},
			{"name": "star", "shape": "star", "size": [5.0, 5.0, 5.0], "at": [0, 20.2, 0], "rot": [90, 0, 0], "color": "#ffd23a", "accent": "#9a6410", "glow": true},
		],
		"anims": {"idle": [["star", "ry", 0.0, 0.0, 0.4, 0.0, 0.0, "spin"], ["band", "s", 0.0, 0.03, 1.2, 0.0]],
			"hit": [["root", "s", 0.0, 0.16, 8.0, 0.0], ["star", "ry", 0.0, 0.0, 2.0, 0.0, 0.0, "spin"]]},
	},
	"fan": {
		"parts": [
			{"name": "frame", "shape": "prism", "points": [[30, -36], [36, -30], [36, 30], [30, 36], [-30, 36], [-36, 30], [-36, -30], [-30, -36]], "size": [6.0], "at": [0, 3.0, 0], "rot": [90, 0, 0], "color": "#9aa0b8", "accent": "#6a7088", "pattern": "speckle", "cell": 2.0, "amount": 0.35},
			{"name": "well", "shape": "cyl", "size": [24.0, 1.0, 24.0], "at": [0, 6.2, 0], "color": "#4a5068", "accent": "#2e3244", "pattern": "mottle", "cell": 2.0, "amount": 0.3},
			{"name": "rotor", "shape": "sphere", "size": [5.0, 3.0, 5.0], "at": [0, 7.5, 0], "color": "#c8ccd8", "accent": "#5a5e6a", "metal": true},
			{"name": "blade1", "parent": "rotor", "shape": "box", "size": [20.0, 1.0, 7.0], "at": [11.0, 0, 0], "rot": [18, 0, 0], "color": "#a8b0c8", "accent": "#4a5068", "metal": true},
			{"name": "blade2", "parent": "rotor", "shape": "box", "size": [20.0, 1.0, 7.0], "at": [-5.5, 0, 9.5], "rot": [18, 120, 0], "color": "#a8b0c8", "accent": "#4a5068", "metal": true},
			{"name": "blade3", "parent": "rotor", "shape": "box", "size": [20.0, 1.0, 7.0], "at": [-5.5, 0, -9.5], "rot": [18, -120, 0], "color": "#a8b0c8", "accent": "#4a5068", "metal": true},
			{"name": "grille", "shape": "ring", "size": [25.0, 1.2, 25.0], "at": [0, 10.0, 0], "color": "#8a90a8", "accent": "#3a4058", "metal": true},
			{"name": "grille2", "shape": "ring", "size": [15.0, 0.8, 15.0], "at": [0, 10.0, 0], "color": "#8a90a8", "accent": "#3a4058", "metal": true},
			{"name": "bar", "shape": "box", "size": [50.0, 1.0, 1.4], "at": [0, 10.0, 0], "color": "#8a90a8", "accent": "#3a4058", "metal": true},
			{"name": "bar2", "shape": "box", "size": [1.4, 1.0, 50.0], "at": [0, 10.0, 0], "color": "#8a90a8", "accent": "#3a4058", "metal": true},
			{"name": "bolt", "shape": "sphere", "size": [2.0, 1.4, 2.0], "at": [31.0, 6.4, 31.0], "mirror": true, "color": "#d8d0c0", "metal": true},
			{"name": "bolt2", "shape": "sphere", "size": [2.0, 1.4, 2.0], "at": [-31.0, 6.4, 31.0], "mirror": true, "color": "#d8d0c0", "metal": true},
			{"name": "gust1", "shape": "ring", "size": [9.0, 0.35, 9.0], "at": [0, 26.0, 0], "color": "#e8f4ff", "accent": "#a8c8e8", "glow": true, "only": ["idle"]},
			{"name": "gust2", "shape": "ring", "size": [6.0, 0.3, 6.0], "at": [0, 44.0, 0], "color": "#e8f4ff", "accent": "#a8c8e8", "glow": true, "only": ["idle"]},
		],
		"anims": {"idle": [["rotor", "ry", 0.0, 0.0, 3.0, 0.0, 0.0, "spin"], ["gust1", "py", 0.0, 6.0, 1.5, 0.0], ["gust2", "py", 0.0, 8.0, 1.5, 0.4], ["gust1", "s", 0.0, 0.25, 1.5, 0.0]],
			"off": [["rotor", "ry", 0.0, 0.0, 0.05, 0.0, 0.0, "spin"]]},
	},
	"geyser": {
		"parts": [
			{"name": "mound", "shape": "sphere", "size": [22.0, 8.0, 22.0], "at": [0, 0, 0], "color": "#8a7a6a", "accent": "#4a3e34", "pattern": "facets", "cell": 3.0, "amount": 0.6},
			{"name": "rock1", "shape": "sphere", "size": [6.0, 4.0, 5.0], "at": [14.0, 4.0, 8.0], "mirror": true, "color": "#7a6a5c", "accent": "#3a2e26", "pattern": "facets", "cell": 2.0},
			{"name": "rock2", "shape": "sphere", "size": [5.0, 3.5, 6.0], "at": [-13.0, 4.0, 10.0], "mirror": true, "color": "#7a6a5c", "accent": "#3a2e26", "pattern": "facets", "cell": 2.0},
			{"name": "vent", "shape": "ring", "size": [8.0, 2.2, 8.0], "at": [0, 7.4, 0], "color": "#6a5a4c", "accent": "#2a201a", "pattern": "mottle", "cell": 1.2},
			{"name": "hole", "shape": "cyl", "size": [6.4, 0.6, 6.4], "at": [0, 7.6, 0], "color": "#2a201a"},
			{"name": "crust", "shape": "ring", "size": [11.0, 1.0, 11.0], "at": [0, 6.2, 0], "color": "#e8d8a0", "accent": "#a89060", "pattern": "speckle", "cell": 0.8},
			{"name": "steam", "shape": "sphere", "size": [5.0, 6.0, 5.0], "at": [0, 12.0, 0], "color": "#f4f8ff", "accent": "#c8d8e8"},
			{"name": "puff", "parent": "steam", "shape": "sphere", "size": [4.0, 3.5, 4.0], "at": [2.0, 6.0, 1.0], "color": "#f4f8ff", "accent": "#c8d8e8"},
			{"name": "jet", "shape": "cyl", "size": [6.0, 150.0, 6.0], "at": [0, 82.0, 0], "color": "#f4f8ff", "accent": "#c8e0f4", "glow": true, "only": ["blast"]},
			{"name": "jet_top", "shape": "sphere", "size": [12.0, 10.0, 12.0], "at": [0, 158.0, 0], "color": "#f4f8ff", "accent": "#c8e0f4", "only": ["blast"]},
		],
		"anims": {"idle": [["steam", "s", 0.0, 0.3, 1.0, 0.0], ["steam", "py", 0.0, 3.0, 1.0, 0.0], ["puff", "py", 0.0, 2.0, 1.3, 0.3]],
			"rumble": [["mound", "rx", 0.0, 2.0, 12.0, 0.0], ["steam", "s", 0.4, 0.3, 6.0, 0.0]],
			"blast": [["jet", "sx", 0.0, 0.15, 10.0, 0.0], ["jet", "sz", 0.0, 0.15, 10.0, 0.25], ["jet_top", "s", 0.0, 0.25, 6.0, 0.0]]},
	},
	"checkpoint": {
		"parts": [
			{"name": "base", "shape": "cyl", "size": [9.0, 3.0, 9.0], "at": [0, 1.5, 0], "color": "#6a6e7c", "accent": "#2e3244", "pattern": "facets", "cell": 2.0},
			{"name": "pole", "shape": "cyl", "size": [1.2, 46.0, 1.2], "at": [0, 26.0, 0], "color": "#d8dce8", "accent": "#6a6e7c", "metal": true},
			{"name": "cross", "shape": "box", "size": [1.8, 11.0, 1.8], "at": [0, 53.5, 0], "color": "#f2c84b", "accent": "#9a6410", "metal": true},
			{"name": "cross_arms", "shape": "box", "size": [1.8, 1.8, 7.0], "at": [0, 55.0, 0], "color": "#f2c84b", "accent": "#9a6410", "metal": true},
			{"name": "flag", "shape": "sphere", "size": [0.4, 0.4, 0.4], "at": [0, 46.0, 0], "color": "#d8dce8"},
			{"name": "cloth", "parent": "flag", "shape": "box", "size": [0.8, 11.0, 17.0], "at": [0, -5.5, 8.8], "color": "#3ac85a", "accent": "#1a6a2a", "pattern": "bands", "cell": 2.0, "amount": 0.35},
			{"name": "mark", "parent": "flag", "shape": "star", "size": [3.2, 3.2, 3.2], "at": [0.6, -5.5, 9.4], "rot": [0, 90, 0], "color": "#fff4a0", "accent": "#c8a040"},
		],
		"anims": {"idle": [["flag", "py", -26.0, 0.0, 1.0, 0.0], ["cloth", "ry", 0.0, 4.0, 0.8, 0.0]],
			"on": [["flag", "py", 0.0, 0.0, 1.0, 0.0], ["cloth", "ry", 0.0, 10.0, 1.6, 0.0], ["mark", "s", 0.1, 0.12, 2.0, 0.0]]},
	},
	"goal": {
		"parts": [
			{"name": "base", "shape": "box", "size": [16.0, 6.0, 16.0], "at": [0, 3.0, 0], "color": "#8a8478", "accent": "#4a4640", "pattern": "facets", "cell": 2.0},
			{"name": "pole", "shape": "cyl", "size": [1.6, 80.0, 1.6], "at": [0, 46.0, 0], "color": "#e8ecf4", "accent": "#7a7e8c", "metal": true},
			{"name": "orb", "shape": "sphere", "size": [4.6, 4.6, 4.6], "at": [0, 88.0, 0], "color": "#ffd23a", "accent": "#9a6410", "glow": true},
			{"name": "flag", "shape": "sphere", "size": [0.4, 0.4, 0.4], "at": [0, 82.0, 0], "color": "#e8ecf4"},
			{"name": "cloth", "parent": "flag", "shape": "box", "size": [0.8, 18.0, 26.0], "at": [0, -9.0, 13.4], "color": "#e8483a", "accent": "#8a1a20", "pattern": "bands", "cell": 3.0, "amount": 0.3},
			{"name": "crown", "parent": "flag", "shape": "star", "size": [5.0, 5.0, 5.0], "at": [0.6, -9.0, 14.0], "rot": [0, 90, 0], "color": "#ffd23a", "accent": "#9a6410", "glow": true},
		],
		"anims": {"idle": [["cloth", "ry", 0.0, 8.0, 1.2, 0.0], ["orb", "s", 0.0, 0.08, 1.0, 0.0]]},
	},
	"saw": {
		"parts": [
			{"name": "blade", "shape": "sphere", "size": [0.5, 0.5, 0.5], "at": [0, 16.0, 0], "color": "#c8ccd8"},
			{"name": "disc", "parent": "blade", "shape": "cyl", "size": [16.0, 1.6, 16.0], "at": [0, 0, 0], "rot": [90, 0, 0], "color": "#c8ccd8", "accent": "#5a5e6a", "metal": true, "pattern": "bands", "cell": 1.4, "amount": 0.4},
			{"name": "hub", "parent": "blade", "shape": "cyl", "size": [4.0, 2.6, 4.0], "at": [0, 0, 0], "rot": [90, 0, 0], "color": "#e8483a", "accent": "#6a0a20"},
			{"name": "t1", "parent": "blade", "shape": "cone", "size": [2.2, 4.0, 1.0], "at": [0, 15.6, 0], "color": "#e8ecf4", "metal": true},
			{"name": "t2", "parent": "blade", "shape": "cone", "size": [2.2, 4.0, 1.0], "at": [0, -15.6, 0], "rot": [0, 0, 180], "color": "#e8ecf4", "metal": true},
			{"name": "t3", "parent": "blade", "shape": "cone", "size": [2.2, 4.0, 1.0], "at": [15.6, 0, 0], "rot": [0, 0, -90], "color": "#e8ecf4", "metal": true},
			{"name": "t4", "parent": "blade", "shape": "cone", "size": [2.2, 4.0, 1.0], "at": [-15.6, 0, 0], "rot": [0, 0, 90], "color": "#e8ecf4", "metal": true},
			{"name": "t5", "parent": "blade", "shape": "cone", "size": [2.2, 4.0, 1.0], "at": [11.0, 11.0, 0], "rot": [0, 0, -45], "color": "#e8ecf4", "metal": true},
			{"name": "t6", "parent": "blade", "shape": "cone", "size": [2.2, 4.0, 1.0], "at": [-11.0, -11.0, 0], "rot": [0, 0, 135], "color": "#e8ecf4", "metal": true},
			{"name": "t7", "parent": "blade", "shape": "cone", "size": [2.2, 4.0, 1.0], "at": [11.0, -11.0, 0], "rot": [0, 0, -135], "color": "#e8ecf4", "metal": true},
			{"name": "t8", "parent": "blade", "shape": "cone", "size": [2.2, 4.0, 1.0], "at": [-11.0, 11.0, 0], "rot": [0, 0, 45], "color": "#e8ecf4", "metal": true},
		],
		"anims": {"idle": [["blade", "rz", 0.0, 0.0, 2.5, 0.0, 0.0, "spin"]]},
	},
	"cannon": {
		"parts": [
			{"name": "base", "shape": "box", "size": [20.0, 6.0, 18.0], "at": [0, 3.0, 0], "color": "#7a5a3a", "accent": "#3a2a1a", "pattern": "grain", "cell": 1.4, "amount": 0.5},
			{"name": "wheel", "shape": "cyl", "size": [6.0, 2.0, 6.0], "at": [0, 6.0, 9.6], "rot": [90, 0, 0], "mirror": true, "color": "#5a3a22", "accent": "#2a1a10", "pattern": "grain", "cell": 1.0},
			{"name": "hubcap", "shape": "sphere", "size": [1.6, 1.6, 1.0], "at": [0, 6.0, 10.8], "mirror": true, "color": "#8a8478", "metal": true},
			{"name": "barrel", "shape": "cyl", "size": [6.0, 22.0, 6.0], "at": [3.0, 13.0, 0], "rot": [0, 0, -75], "color": "#3a3e52", "accent": "#14161f", "metal": true, "pattern": "bands", "cell": 2.0, "amount": 0.3},
			{"name": "muzzle", "parent": "barrel", "shape": "ring", "size": [6.2, 1.4, 6.2], "at": [0, 11.0, 0], "color": "#5a6078", "accent": "#2a3048", "metal": true},
			{"name": "bore", "parent": "barrel", "shape": "cyl", "size": [4.2, 0.4, 4.2], "at": [0, 11.2, 0], "color": "#0a0a10"},
			{"name": "band", "parent": "barrel", "shape": "ring", "size": [6.3, 1.0, 6.3], "at": [0, -4.0, 0], "color": "#f2c84b", "accent": "#9a6410", "metal": true},
			{"name": "skull", "shape": "sphere", "size": [2.4, 2.4, 0.8], "at": [0, 3.4, 9.2], "mirror": true, "color": "#f4f0e0", "accent": "#a8a090"},
		],
		"anims": {"idle": [["barrel", "rz", 0.0, 2.0, 0.6, 0.0]]},
	},
	"spike_trap": {
		"parts": [
			{"name": "plate", "shape": "prism", "points": [[32, -38], [38, -32], [38, 32], [32, 38], [-32, 38], [-38, 32], [-38, -32], [-32, -38]], "size": [3.0], "at": [0, 1.5, 0], "rot": [90, 0, 0], "color": "#8a8e9a", "accent": "#5a5e6a", "pattern": "speckle", "cell": 2.0, "amount": 0.4},
			{"name": "hole0", "shape": "cyl", "size": [5.4, 0.3, 5.4], "at": [-22.0, 3.05, -22.0], "color": "#22242e"},
			{"name": "hole1", "shape": "cyl", "size": [5.4, 0.3, 5.4], "at": [0.0, 3.05, -22.0], "color": "#22242e"},
			{"name": "hole2", "shape": "cyl", "size": [5.4, 0.3, 5.4], "at": [22.0, 3.05, -22.0], "color": "#22242e"},
			{"name": "hole3", "shape": "cyl", "size": [5.4, 0.3, 5.4], "at": [-22.0, 3.05, 0.0], "color": "#22242e"},
			{"name": "hole4", "shape": "cyl", "size": [5.4, 0.3, 5.4], "at": [0.0, 3.05, 0.0], "color": "#22242e"},
			{"name": "hole5", "shape": "cyl", "size": [5.4, 0.3, 5.4], "at": [22.0, 3.05, 0.0], "color": "#22242e"},
			{"name": "hole6", "shape": "cyl", "size": [5.4, 0.3, 5.4], "at": [-22.0, 3.05, 22.0], "color": "#22242e"},
			{"name": "hole7", "shape": "cyl", "size": [5.4, 0.3, 5.4], "at": [0.0, 3.05, 22.0], "color": "#22242e"},
			{"name": "hole8", "shape": "cyl", "size": [5.4, 0.3, 5.4], "at": [22.0, 3.05, 22.0], "color": "#22242e"},
			{"name": "tips", "shape": "box", "size": [1.0, 0.4, 1.0], "at": [0, 2.0, 0], "color": "#1a1c24"},
			{"name": "s1", "parent": "tips", "shape": "cone", "size": [4.6, 21.0, 4.6], "at": [-22.0, 0, -22.0], "color": "#d8dce8", "accent": "#6a6e7c", "metal": true},
			{"name": "s2", "parent": "tips", "shape": "cone", "size": [4.6, 21.0, 4.6], "at": [0, 0, -22.0], "color": "#d8dce8", "accent": "#6a6e7c", "metal": true},
			{"name": "s3", "parent": "tips", "shape": "cone", "size": [4.6, 21.0, 4.6], "at": [22.0, 0, -22.0], "color": "#d8dce8", "accent": "#6a6e7c", "metal": true},
			{"name": "s4", "parent": "tips", "shape": "cone", "size": [4.6, 21.0, 4.6], "at": [-22.0, 0, 0], "color": "#d8dce8", "accent": "#6a6e7c", "metal": true},
			{"name": "s5", "parent": "tips", "shape": "cone", "size": [4.6, 21.0, 4.6], "at": [0, 0, 0], "color": "#d8dce8", "accent": "#6a6e7c", "metal": true},
			{"name": "s6", "parent": "tips", "shape": "cone", "size": [4.6, 21.0, 4.6], "at": [22.0, 0, 0], "color": "#d8dce8", "accent": "#6a6e7c", "metal": true},
			{"name": "s7", "parent": "tips", "shape": "cone", "size": [4.6, 21.0, 4.6], "at": [-22.0, 0, 22.0], "color": "#d8dce8", "accent": "#6a6e7c", "metal": true},
			{"name": "s8", "parent": "tips", "shape": "cone", "size": [4.6, 21.0, 4.6], "at": [0, 0, 22.0], "color": "#d8dce8", "accent": "#6a6e7c", "metal": true},
			{"name": "s9", "parent": "tips", "shape": "cone", "size": [4.6, 21.0, 4.6], "at": [22.0, 0, 22.0], "color": "#d8dce8", "accent": "#6a6e7c", "metal": true},
			{"name": "rivet", "shape": "sphere", "size": [1.8, 1.2, 1.8], "at": [35.0, 3.0, 35.0], "mirror": true, "color": "#a8acb8", "metal": true},
			{"name": "rivet2", "shape": "sphere", "size": [1.8, 1.2, 1.8], "at": [-35.0, 3.0, 35.0], "mirror": true, "color": "#a8acb8", "metal": true},
		],
		"anims": {"idle": [["tips", "py", 0.0, 0.0, 1.0, 0.0]],
			"warn": [["tips", "py", -13.0, 0.0, 1.0, 0.0], ["tips", "px", 0.0, 0.8, 14.0, 0.0]],
			"down": [["tips", "py", -19.5, 0.0, 1.0, 0.0]]},
	},
}

const PETS := [  # (body, cheek, kind) per pet (tools/make_sprites.py SPROUTS, generated)
	["#ffe6a8", "#ffa0a0", "leaves"], ["#ffc8dc", "#ff7aa0", "flower"], ["#bfe4ff", "#ff9ab0", "bigleaf"], ["#e0ccff", "#ff9ac8", "mushroom"], ["#c8f4d8", "#ffa0a0", "acorn"], ["#ffd8b8", "#ff8a8a", "bow"],
	["#fff2a0", "#ffa070", "crown"], ["#f4f6ff", "#ffb0c8", "beanie"], ["#ffe4cc", "#ff9a70", "star"], ["#d4f4e8", "#ff8ac0", "berries"], ["#fff0d8", "#ffb088", "sprout"], ["#e8d4ff", "#ffa0d8", "crystal"],
	["#ffd4d8", "#ff7090", "horn"], ["#d8ffe4", "#ff90b0", "hat"], ["#ffead4", "#ff9880", "antlers"], ["#e4f0ff", "#ffa8d0", "shell"], ["#fff4e0", "#ffb070", "feather"], ["#d4ffe8", "#ff88a8", "petal"],
	["#ffcf98", "#ff8aa0", "cat"], ["#f4f4ff", "#ffa0c0", "bunny"], ["#9ae07a", "#ff9a9a", "frog"], ["#ff9a7a", "#ffd0a0", "dragon"], ["#eef2ff", "#c8d0ff", "ghost"], ["#c8d0e0", "#ff9ab0", "robot"],
	["#b8ffb0", "#7ad8ff", "alien"], ["#3a4a6a", "#ff9ab0", "penguin"], ["#ffd23a", "#ff8a6a", "bee"], ["#c8a8ff", "#ff9ad8", "squid"], ["#8ad86a", "#ffb07a", "dino"], ["#ff9a4a", "#ffd0a0", "fox"],
	["#c8a07a", "#ff9a8a", "owl"], ["#7ae0c8", "#3ab0a0", "slime"], ["#ff9a2a", "#ffd23a", "pumpkin"], ["#9ad87a", "#ff8ab0", "cactus"], ["#f4faff", "#ffa8b8", "snowman"], ["#ffb0e0", "#ff7ac0", "jelly"],
	["#fff4a0", "#ffb070", "starry"], ["#b08a6a", "#ff9a9a", "mole"], ["#ffcf8a", "#ff9a9a", "hamster"], ["#e8c8a0", "#ff9aa0", "puppy"], ["#f8f8f8", "#ffb0c0", "panda"], ["#b8bcc8", "#ff9ab0", "koala"],
	["#ffb8c8", "#ff7a9a", "pig"], ["#f8f4ec", "#ffa8b0", "sheep"], ["#c8945a", "#ffb08a", "monkey"], ["#ffc04a", "#ff9a6a", "lion"], ["#a8784a", "#ff9a8a", "bear"], ["#fff07a", "#ffb070", "chick"],
	["#c8c8d0", "#ffa0b8", "mouse"], ["#a8a8b0", "#ff9ab0", "raccoon"], ["#8ad87a", "#ffb08a", "turtle"], ["#d8b08a", "#ff9a9a", "hedgehog"], ["#d8a06a", "#ff9a9a", "fawn"], ["#fff4a0", "#ffa070", "duckling"],
	["#6a5a8a", "#ff8ab0", "bat"], ["#a8c0d8", "#ff9ab0", "seal"], ["#a87a5a", "#ffa08a", "otter"], ["#ff8a5a", "#ffd0a0", "crab"], ["#ff6a3a", "#ffd23a", "phoenix"], ["#a8c8e8", "#ff9ab0", "narwhal"],
	["#ffb0d0", "#ff7aa0", "axolotl"], ["#b8865a", "#ff9a8a", "capybara"], ["#d8642a", "#ffd0a0", "redpanda"], ["#f4ead8", "#ffa8b0", "llama"], ["#ff8ab8", "#ff5a8a", "flamingo"], ["#2a8aa8", "#ffd23a", "peacock"],
	["#4a7ac8", "#a8d8ff", "whale"], ["#b07ad8", "#ff9ad8", "octopus"], ["#8a9ab0", "#ff9ab0", "shark"], ["#ff9a3a", "#ffd0a0", "tiger"], ["#f4f4f4", "#ffa0b8", "zebra"], ["#a8aab8", "#ff9ab0", "elephant"],
	["#4ac85a", "#ffd23a", "parrot"], ["#c8aa8a", "#ff9a9a", "sloth"], ["#e8c87a", "#ff9a8a", "griffin"], ["#fff4ec", "#ff6a8a", "kitsune"], ["#3ac89a", "#ffd23a", "goldragon"], ["#f4f0ff", "#ff9ad8", "prism"],
	["#ff8ac8", "#ff4a8a", "flower"], ["#8ad0ff", "#ff9ac8", "snowman"], ["#b07aff", "#ffb0e0", "pumpkin"], ["#4a8aff", "#ffb04a", "dragon"], ["#e89a5a", "#ff6a5a", "hat"], ["#6ae0d0", "#ff9ab8", "shell"],
	["#ff8a7a", "#ffe07a", "cactus"], ["#c0f04a", "#ff7ad8", "alien"], ["#a8a5ab", "#ff8a2a", "cockatiel"],
	["#ffe066", "#ff9a5a", "kingchick"], ["#7ac85a", "#ffd23a", "slimeking"], ["#bfe8ff", "#ff9ab0", "frostling"], ["#e4dcff", "#c8a0ff", "phantling"], ["#efe6d2", "#ff9a9a", "boneling"], ["#e8484a", "#ffd0a0", "drakeling"], ["#8a5a3a", "#ffb0a0", "calf"], ["#e8c49a", "#ff9a8a", "piratepup"], ["#f0c860", "#ff9a6a", "sphinx"], ["#8af06a", "#c8ffb0", "zorbling"],
	["#efdcb8", "#ffa8b0", "lazyllama"], ["#fff2c4", "#ff9ab8", "annabanana"],  # (the secret pets: Followers.CODE_PETS)
	# the wild pets (Followers.WILD_FROM)
	["#f2f6ff", "#ffa8b8", "polarbear"], ["#dbe8fb", "#ff9ab8", "arcticfox"], ["#b07a4c", "#ff9a8a", "reindeer"], ["#8296b8", "#ffa8b8", "husky"], ["#e6f4ff", "#8ab8ff", "yeti"],
	["#b58a78", "#ff9a8a", "walrus"], ["#e4e9f4", "#ff9ab0", "snowleopard"], ["#bfe6ff", "#ff9ad0", "snowflake"], ["#fbfcff", "#ffb0cc", "cloud"], ["#3c4468", "#ff9a6a", "toucan"],
	["#5aaaf2", "#ff9a8a", "bluebird"], ["#c9a4f4", "#ff8ac0", "butterfly"], ["#fff3fb", "#ff9ac8", "pegasus"], ["#8a5c3c", "#ffb08a", "eagle"], ["#efe6da", "#ff9a9a", "goat"],
	["#fdfbf6", "#ff9ab0", "dairycow"], ["#9c9fb2", "#ff9aa8", "donkey"], ["#ffd667", "#ff9a6a", "pufferfish"], ["#ff9fc4", "#ff6a9a", "seahorse"], ["#ea473e", "#ffb090", "ladybug"],
]

const FEATURES := {  # each kind's features (tools/ink_props.py PET, generated)
	"kingchick": ["comb", "beak"], "slimeking": ["drips", "crown"], "frostling": ["crystal", "spikes_back"],
	"phantling": ["hem", "crown"], "boneling": ["crown", "bolts"], "drakeling": ["horns", "wings_small"],
	"calf": ["horns", "snout"], "piratepup": ["eyepatch", "witchhat"], "sphinx": ["stripes", "crown"],
	"zorbling": ["antennae", "sparkles"],
	"lazyllama": ["ears_droopy", "blanket", "hooves", "wool_top", "muzzle_llama", "zzz", "lids"], "annabanana": ["peel_flaps", "peel_hood", "bow_side"],
	"polarbear": ["ears_round", "muzzle", "scarf_blue"], "arcticfox": ["tail_fluff", "ears_pointy", "muzzle"], "reindeer": ["ears_side", "antlers", "muzzle_pale", "nose_red"],
	"husky": ["tail_fluff", "ears_pointy", "husky_face", "nose_dark"], "yeti": ["shag", "horns", "yeti_face"], "walrus": ["flippers", "muzzle_pale", "nose_dark", "tusks"],
	"snowleopard": ["tail_spot", "ears_round", "rosettes", "muzzle_pale", "nose_pink"], "snowflake": ["flake_top", "sparkles"], "cloud": ["puffs"],
	"toucan": ["wings_small", "toucan_face", "bigbill", "crest"], "bluebird": ["wings_small", "belly_warm", "beak", "tuft"], "butterfly": ["wings_butterfly", "antennae"],
	"pegasus": ["wings_feather", "ears_pointy", "mane_rainbow", "muzzle_pink"], "eagle": ["wings_small", "eagle_head", "beak"], "goat": ["ears_side", "horns_curl", "muzzle_pale", "nose_pink", "beard"],
	"dairycow": ["patches", "ears_side", "horns", "muzzle_pink", "bell"], "donkey": ["ears_long", "mane_short", "muzzle_pale", "nose_dark"], "pufferfish": ["spikes_all", "flippers", "belly"],
	"seahorse": ["curl_tail", "crest_fin", "snout_tube"], "ladybug": ["wingcase", "antennae"],
	"leaves": ["leaves"], "flower": ["flower"], "bigleaf": ["bigleaf"], "mushroom": ["toadstool"], "acorn": ["acorn"],
	"bow": ["bow"], "crown": ["crown"], "beanie": ["beanie"], "star": ["startop"], "berries": ["berries"],
	"sprout": ["babysprout"], "crystal": ["crystal"], "horn": ["unihorn"], "hat": ["witchhat"], "antlers": ["antlers"],
	"shell": ["snailshell"], "feather": ["feather"], "petal": ["petals"], "cat": ["ears_pointy", "whiskers"], "bunny": ["ears_long"],
	"frog": ["frogeyes"], "dragon": ["horns", "wings_small"], "ghost": ["hem"], "robot": ["antenna", "bolts"], "alien": ["antennae"],
	"penguin": ["beak", "belly"], "bee": ["stripes", "wings_bug", "antennae"], "squid": ["tentacles"], "dino": ["spikes_back"], "fox": ["ears_pointy", "muzzle"],
	"owl": ["tufts", "beak"], "slime": ["drips"], "pumpkin": ["stem", "ribs"], "cactus": ["spines", "topflower"], "snowman": ["scarf", "nose_carrot"],
	"jelly": ["tentacles"], "starry": ["sparkles"], "mole": ["snout_pink"], "hamster": ["ears_round", "cheeks_big"], "puppy": ["ears_floppy"],
	"panda": ["ears_round_dark", "eyepatch"], "koala": ["ears_fluffy", "nose_big"], "pig": ["ears_pointy", "snout"], "sheep": ["wool"], "monkey": ["ears_side", "face"],
	"lion": ["mane"], "bear": ["ears_round", "muzzle"], "chick": ["beak", "tuft"], "mouse": ["ears_big"], "raccoon": ["ears_pointy", "mask"],
	"turtle": ["shell_back"], "hedgehog": ["spikes_back"], "fawn": ["ears_side", "spots"], "duckling": ["bill", "tuft"], "bat": ["ears_pointy", "wings_bat"],
	"seal": ["whiskers", "flippers"], "otter": ["ears_round", "whiskers"], "crab": ["claws", "eyestalks"], "phoenix": ["crest_fire", "beak"], "narwhal": ["unihorn", "flippers"],
	"axolotl": ["gills"], "capybara": ["ears_round", "nose_big"], "redpanda": ["ears_pointy", "mask_white"], "llama": ["ears_long", "wool"], "flamingo": ["beak", "crest"],
	"peacock": ["fan", "crest"], "whale": ["spout", "flippers"], "octopus": ["tentacles"], "shark": ["fin", "teeth"], "tiger": ["ears_pointy", "stripes"],
	"zebra": ["ears_side", "stripes"], "elephant": ["ears_big", "trunk"], "parrot": ["beak", "crest"], "sloth": ["mask", "face"], "griffin": ["beak", "wings_small"],
	"kitsune": ["ears_pointy", "tails"], "goldragon": ["horns", "wings_small", "spikes_back"], "prism": ["facets"], "cockatiel": ["tiel_face", "tiel_wings", "tiel_crest", "tiel_cheeks", "tiel_beak"],
}

const BODY := Vector3(5.2, 4.8, 5.6)  # a pet's round body: half its depth (x, forward), height and width
const BODY_Y := 5.0                   # ...its middle above the ground
const PET_SCALE := 0.96               # (built in its sprite's own pixels, drawn on a 2x grid at 0.012 world units each: 2 x 0.012 / 0.02)
const PROP_SCALE := 2.0               # the rest: built in their sprites' pixels, drawn on a 2x grid at 0.02 world units each
const LEAF := "#5fae44"
const STEM := "#3f7a2a"
const BONE := "#ece4d4"
const GOLD := "#f2c84b"
const INK := "#1f1420"
const PINK := "#f0a8b8"
const SHADE := "#3a2244"

static var _pets := {}


static func has(key: String) -> bool:
	if key.begins_with("seed_"):  # (the islands' seeds: SeedModels)
		return SeedModels.has(key)
	if key.begins_with("pet_"):
		var v := key.substr(4)
		return v.is_valid_int() and int(v) >= 0 and int(v) < PETS.size()
	return MODELS.has(key)


## A model's raw definition (BossModel.def_of works its shortcuts out).
static func raw(key: String) -> Dictionary:
	if key.begins_with("seed_"):
		return SeedModels.raw(key)
	if key.begins_with("pet_"):
		return pet(int(key.substr(4))) if has(key) else {}
	var d: Dictionary = MODELS.get(key, {})
	if d.is_empty() or d.has("like") or d.has("scale"):
		return d
	d = d.duplicate()
	d["scale"] = PROP_SCALE
	return d


static func mix(a: String, b: String, t: float) -> String:
	return "#" + Color(a).lerp(Color(b), t).to_html(false)


## A pet's part, on its body (places relative to the body's middle: +x forward, +y up, +z its right).
static func _p(name: String, shape: String, size: Array, at: Variant, color: String, more := {}) -> Dictionary:
	var d := {"name": name, "parent": "body", "shape": shape, "size": size, "at": _v(at) if at is Vector3 else at, "color": color}
	d.merge(more, true)
	return d


static func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]


## The point on the body's surface at side z and height y (front: 1 the face side, -1 the back), `out` along it.
static func _surf(z: float, y: float, front := 1.0, out := 0.0) -> Vector3:
	var k := 1.0 - pow(z / BODY.z, 2) - pow(y / BODY.y, 2)
	var p := Vector3(BODY.x * sqrt(maxf(k, 0.0)) * front, y, z)
	return p + _normal(p) * out


## The point on the body's surface in a direction (azimuth round from the front toward +z, elevation up), degrees.
static func _dir(az: float, el: float, out := 0.0) -> Vector3:
	var a := deg_to_rad(az)
	var e := deg_to_rad(el)
	var p := Vector3(BODY.x * cos(e) * cos(a), BODY.y * sin(e), BODY.z * cos(e) * sin(a))
	return p + _normal(p) * out


static func _normal(p: Vector3) -> Vector3:
	return Vector3(p.x / (BODY.x * BODY.x), p.y / (BODY.y * BODY.y), p.z / (BODY.z * BODY.z)).normalized()


## The turn (degrees, BossModel's order) that stands a part's +y along `n` (a limb hangs along -y: give it -n).
static func _rot_to(n: Vector3) -> Array:
	var u := n.normalized()
	if u.dot(Vector3.UP) < -0.999:
		return [180, 0, 0]
	var e := Basis(Quaternion(Vector3.UP, u)).get_euler()
	return [snappedf(rad_to_deg(e.x), 0.1), snappedf(rad_to_deg(e.y), 0.1), snappedf(rad_to_deg(e.z), 0.1)]


## The body's radius in a flat direction (degrees round from the front): for rings and stripes that hug it.
static func _reach(az: float) -> float:
	var a := deg_to_rad(az)
	return 1.0 / sqrt(pow(cos(a) / BODY.x, 2) + pow(sin(a) / BODY.z, 2))


## A 4-point star's outline (radius r), for a prism.
static func _star4(r: float) -> Array:
	var k := r * 0.28
	return [[0, r], [k, k], [r, 0], [k, -k], [0, -r], [-k, -k], [-r, 0], [-k, k]]


## A pet (Followers' variant v) as a model: its round body in its colour with its face and blush, and its kind's
## features (FEATURES, as tools/ink_props.py draws them), each built round the body. Its animations follow its
## sprite's: idle (a breath on the sprite's bob), hop (squash, then stretch, on the sprite's two hop frames) and
## happy (eyes shut in a smile).
static func pet(v: int) -> Dictionary:
	if _pets.has(v):
		return _pets[v]
	var row: Array = PETS[posmod(v, PETS.size())]
	var body := str(row[0])
	var cheek := str(row[1])
	var kind := str(row[2])
	var feats: Array = FEATURES.get(kind, [])
	var dark := mix(body, SHADE, 0.45)
	var b := {"name": "body", "shape": "sphere", "size": [BODY.x, BODY.y, BODY.z], "at": [0, BODY_Y, 0], "color": body,
		"accent": mix(body, SHADE, 0.32), "pattern": "mottle", "cell": 2.4, "amount": 0.32}
	if kind == "prism":
		b.merge({"pattern": "facets", "cell": 2.2, "accent": "#9ab8f0", "amount": 0.55}, true)
	elif kind in ["sheep", "llama", "lazyllama", "koala", "hamster", "lion", "bear", "mole", "polarbear",
			"arcticfox", "reindeer", "husky", "yeti", "snowleopard", "goat", "donkey", "pegasus", "cloud"]:
		b.merge({"pattern": "speckle", "cell": 0.9, "amount": 0.3}, true)  # (fur)
	elif kind in ["dino", "dragon", "goldragon", "turtle", "frog", "pufferfish", "seahorse"]:
		b.merge({"pattern": "scales", "cell": 1.3, "amount": 0.35}, true)
	var parts: Array = [b]
	var masked := feats.has("face") or feats.has("mask") or feats.has("mask_white") or feats.has("eyepatch") or feats.has("tiel_face") \
		or feats.has("yeti_face") or feats.has("toucan_face") or feats.has("eagle_head") or feats.has("husky_face")
	var eye_at := _surf(2.2, 0.6, 1.0, -0.32 + (0.55 if masked else 0.0))
	if feats.has("frogeyes"):
		eye_at = Vector3(2.1, 4.5, 2.5)
	if not feats.has("tiel_cheeks") and not feats.has("cheeks_big"):
		parts.append(_p("blush", "sphere", [0.85, 0.28, 1.0], _surf(3.3, -1.0, 1.0, -0.1), cheek,
			{"mirror": true, "rot": _rot_to(_normal(_surf(3.3, -1.0))), "accent": mix(cheek, "#ffffff", 0.35), "amount": 0.3, "cell": 0.6}))
	var mouth_y := -1.5
	parts.append(_p("mouth", "sphere", [0.3, 0.22, 0.62], _surf(0, mouth_y, 1.0, -0.12), "#3a2a2a", {"hide": ["happy"], "accent": "#1a1014"}))
	parts.append(_p("mouth_open", "sphere", [0.4, 0.55, 0.7], _surf(0, mouth_y - 0.2, 1.0, -0.2), "#3a2a2a",
		{"only": ["happy"], "accent": "#c84a6a", "pattern": "bands", "cell": 0.5, "amount": 0.5}))
	for tok: String in feats:
		_feature(tok, parts, body, cheek, dark)
	var names := {}
	for part: Dictionary in parts:
		names[str(part.name)] = true
	# its animations: the whole of it breathes and hops; what dangles or flaps follows
	var ghost := feats.has("hem")
	var idle: Array = [["root", "sy", 0.0, 0.035, 1.5, 0.0], ["root", "sx", 0.0, -0.018, 1.5, 0.0], ["root", "sz", 0.0, -0.018, 1.5, 0.0]]
	var hop: Array = [["root", "sy", 0.0, 0.13, 4.0, 0.75], ["root", "sx", 0.0, -0.07, 4.0, 0.75], ["root", "sz", 0.0, -0.07, 4.0, 0.75]]
	if ghost:
		idle.append(["root", "py", 1.8, 0.5, 1.5, 0.0])
		hop.append(["root", "py", 1.8, 0.3, 4.0, 0.0])
	var bug := feats.has("wings_bug")
	var sway := {"ear": [5.0, 14.0, "rx"], "leaf": [6.0, 14.0, "rx"], "tail_a": [12.0, 18.0, "ry"], "tail_b": [8.0, 14.0, "rz"],
		"flipper": [12.0, 24.0, "rx"], "trunk": [6.0, 12.0, "rz"], "pincer": [10.0, 16.0, "rz"], "scarf_tail": [8.0, 16.0, "rx"],
		"wing_j": [16.0 if bug else 10.0, 26.0 if bug else 22.0, "rx"], "feather": [6.0, 12.0, "rx"], "fan_mid": [3.0, 6.0, "rx"]}
	for n: String in sway:
		if names.has(n):
			var s: Array = sway[n]
			idle.append([n, s[2], 0.0, s[0], 9.0 if n == "wing_j" and bug else 1.5, 0.15])
			hop.append([n, s[2], 0.0, s[1], 9.0 if n == "wing_j" and bug else 4.0, 0.6])
	for i in 6:
		for pre in ["tent%d", "gill%d", "hem%d", "drip%d"]:
			var n: String = pre % i
			if names.has(n):
				idle.append([n, "rx", 0.0, 8.0, 1.5, i * 0.17])
				hop.append([n, "rx", 0.0, 16.0, 4.0, 0.5 + i * 0.1])
	for n in ["spark1", "spark2", "star_top"]:
		if names.has(n):
			idle.append([n, "ry", 0.0, 0.0, 0.35, 0.0, 0.0, "spin"])
			hop.append([n, "ry", 0.0, 0.0, 0.35, 0.0, 0.0, "spin"])
	if feats.has("lids"):  # (dozing: long slow breaths)
		idle[0] = ["root", "sy", 0.0, 0.07, 0.5, 0.0]
	for n in ["zed0", "zed1"]:
		if names.has(n):
			idle.append([n, "py", 0.0, 0.8, 0.5, 0.0 if n == "zed0" else 0.4])
			hop.append([n, "py", 0.0, 0.8, 0.5, 0.0 if n == "zed0" else 0.4])
	for n in ["drop", "orb"]:
		if names.has(n):
			idle.append([n, "py", 0.0, 0.35, 1.5, 0.0])
	var happy: Array = idle.duplicate()
	happy.append(["eye", "sy", -0.7, 0.0, 1.0, 0.0])
	happy.append(["root", "rz", 0.0, 7.0, 2.5, 0.0])
	var d := {"scale": PET_SCALE, "ink": 0.55,
		"eyes": [{"parent": "body", "at": _v(eye_at), "size": 0.95, "white": INK, "pupil": false}],
		"parts": parts, "anims": {"idle": idle, "hop": hop, "happy": happy}}
	_pets[v] = d
	return d


static func _stem(h: float, lean := 0.0) -> Dictionary:
	return _p("stem", "limb", [0.42, 0.3, h], [0, 4.3, 0], STEM, {"rot": [180, 0, lean], "accent": "#2a5a1a", "pattern": "grain", "cell": 0.8})


## One feature (FEATURES) built onto a pet.
static func _feature(tok: String, parts: Array, body: String, cheek: String, dark: String) -> void:
	match tok:
		"scarf_blue":
			parts.append(_p("scarf", "ring", [4.45, 0.95, 4.8], [0, -2.6, 0], "#3f7ad0", {"accent": "#e8f2ff", "pattern": "bands", "cell": 0.9, "amount": 0.55}))
			parts.append(_p("scarf_tail", "box", [0.7, 2.6, 1.3], [2.6, -4.0, 3.6], "#3f7ad0", {"rot": [0, -30, 10], "accent": "#e8f2ff", "pattern": "bands", "cell": 0.9, "amount": 0.55}))
		"tail_fluff":  # a big soft tail, pale at the tip, curled up behind
			parts.append(_p("tail_b", "limb", [1.1, 2.1, 3.6], [-4.2, -1.6, 0], body, {"rot": [0, 0, -125], "accent": dark, "pattern": "grain", "cell": 0.6, "amount": 0.35}))
			parts.append(_p("tail_tip", "sphere", [1.9, 2.3, 1.9], [0, -4.4, 0], mix(body, "#ffffff", 0.75), {"parent": "tail_b", "accent": mix(body, SHADE, 0.12), "pattern": "grain", "cell": 0.5, "amount": 0.35}))
		"tail_spot":  # a long thick tail, banded
			parts.append(_p("tail_b", "limb", [1.1, 1.2, 4.2], [-4.4, -2.0, 0], body, {"rot": [0, 0, -120], "accent": "#4a5068", "pattern": "bands", "cell": 1.3, "amount": 0.8}))
			parts.append(_p("tail_tip", "limb", [1.2, 0.9, 2.6], [0, -4.0, 0], body, {"parent": "tail_b", "rot": [0, 0, -50], "accent": "#4a5068", "pattern": "bands", "cell": 1.3, "amount": 0.8}))
		"muzzle_pale", "muzzle_pink":
			var col := mix(body, "#fff6ea", 0.62) if tok == "muzzle_pale" else "#ffb8c6"
			parts.append(_p("muzzle", "sphere", [1.6, 1.5, 2.5], [3.95, -1.6, 0], col, {"accent": mix(col, SHADE, 0.18), "pattern": "speckle", "cell": 0.5, "amount": 0.25}))
			if tok == "muzzle_pink":
				parts.append(_p("nostril", "sphere", [0.25, 0.35, 0.3], [5.42, -1.3, 0.8], "#a85a70", {"mirror": true}))
		"nose_red":
			parts.append(_p("nose", "sphere", [0.95, 0.95, 1.0], [5.5, -0.8, 0], "#ff4a3a", {"glow": true}))
		"nose_dark", "nose_pink":
			parts.append(_p("nose", "sphere", [0.6, 0.5, 0.8], [5.45, -0.8, 0], "#2a2030" if tok == "nose_dark" else "#ff8aa0", {"accent": "#140a0e" if tok == "nose_dark" else "#c85a74"}))
		"husky_face":  # the white mask: two arches over the eyes, and a white muzzle
			parts.append(_p("mask_side", "sphere", [1.0, 2.0, 1.75], _surf(2.0, 0.1, 1.0, -0.5), "#f8faff", {"mirror": true, "accent": "#c8d2e4", "pattern": "speckle", "cell": 0.5, "amount": 0.25}))
			parts.append(_p("muzzle", "sphere", [1.6, 1.6, 2.3], [3.95, -1.6, 0], "#f8faff", {"accent": "#c8d2e4", "pattern": "speckle", "cell": 0.5, "amount": 0.25}))
			parts.append(_p("brow", "sphere", [0.4, 0.45, 0.55], _surf(1.9, 2.5, 1.0, 0.0), "#f8faff", {"mirror": true, "accent": "#c8d2e4"}))
		"yeti_face":
			parts.append(_p("face", "sphere", [1.6, 2.7, 3.7], [3.8, -0.2, 0], "#8fb8e8", {"accent": "#6a92cc", "pattern": "mottle", "cell": 0.8, "amount": 0.3}))
			parts.append(_p("fang", "cone", [0.3, 0.75, 0.3], [5.0, -1.9, 1.0], BONE, {"mirror": true}))
		"shag":  # long shaggy fur, in two rings of tufts
			for i in 6:
				var a := deg_to_rad(90.0 - 36.0 * i)
				var at := Vector3(0.6, (BODY.y - 0.2) * sin(a), (BODY.z - 0.2) * cos(a)) * 0.95
				parts.append(_p("shag%d" % i, "cone", [1.5, 2.3, 1.3], at, body, {"mirror": i > 0 and i < 5, "rot": _rot_to(Vector3(0.1, sin(a) - 0.35, cos(a))), "accent": "#b8d4f0", "pattern": "grain", "cell": 0.5, "amount": 0.5}))
			for i in 4:
				var a := deg_to_rad(70.0 - 40.0 * i)
				var at := Vector3(-2.8, (BODY.y - 0.7) * sin(a), (BODY.z - 0.7) * cos(a)) * 0.95
				parts.append(_p("shagb%d" % i, "cone", [1.4, 2.2, 1.2], at, mix(body, "#a8c8f0", 0.3), {"mirror": true, "rot": _rot_to(Vector3(-0.5, sin(a) - 0.35, cos(a))), "accent": "#a0c0e4", "pattern": "grain", "cell": 0.5, "amount": 0.5}))
		"tusks":
			parts.append(_p("tusk", "cone", [0.5, 3.0, 0.5], [4.9, -2.2, 1.25], "#fff8e6", {"mirror": true, "rot": [180, 0, 0], "accent": "#d0bf9a", "pattern": "bands", "cell": 0.6, "amount": 0.35}))
			parts.append(_p("whisk1", "limb", [0.1, 0.07, 2.2], [4.9, -1.5, 2.0], INK, {"mirror": true, "rot": _rot_to(-Vector3(0.25, 0.1, 1.0))}))
		"rosettes":
			var where := [[3.2, 2.5, 1.0], [0.0, 3.7, 1.0], [3.6, 2.4, -1.0], [1.4, 3.4, -1.0], [4.7, -0.6, -1.0], [2.2, 0.4, -1.0], [5.1, 1.2, 1.0]]
			for i in where.size():
				var w: Array = where[i]
				var at := _surf(w[0], w[1], w[2], -0.06)
				parts.append(_p("ros%d" % i, "ring", [0.75, 0.3, 0.68], at, "#4a5068", {"mirror": float(w[0]) > 0.0, "rot": _rot_to(_normal(at)), "accent": "#2a3044"}))
		"flake_top":  # a six-pointed snowflake on its head
			parts.append(_p("star_top", "sphere", [0.5, 0.75, 0.75], [0, 7.9, 0], "#eafaff", {"glow": true}))
			for i in 3:
				parts.append(_p("arm%d" % i, "gem", [0.42, 6.2, 0.42], [0, -3.1 * cos(i * PI / 3.0), -3.1 * sin(i * PI / 3.0)], "#e0f6ff", {"parent": "star_top", "rot": [i * 60.0, 0, 0], "accent": "#7ac0f4", "pattern": "facets", "cell": 0.6, "amount": 0.5}))
			parts.append(_p("frost", "gem", [0.7, 1.7, 0.7], _surf(4.6, 1.9, 1.0, -0.5), "#e0f6ff", {"mirror": true, "rot": [50, 0, 0], "accent": "#7ac0f4", "pattern": "facets", "cell": 0.6, "amount": 0.5}))
		"puffs":  # all cloud: soft puffs the whole way round
			for w: Array in [[0.0, 88.0, 3.0], [52.0, 48.0, 2.5], [128.0, 48.0, 2.6], [180.0, 44.0, 2.4], [78.0, 4.0, 2.5], [122.0, 0.0, 2.7], [180.0, -6.0, 2.8], [60.0, -38.0, 2.3], [130.0, -38.0, 2.4]]:
				parts.append(_p("puff%d_%d" % [w[0], w[1]], "sphere", [w[2], float(w[2]) * 0.86, w[2]], _dir(w[0], w[1], -0.7), "#ffffff", {"mirror": w[0] > 0.0 and w[0] < 180.0, "accent": "#c4dcfa", "pattern": "mottle", "cell": 1.1, "amount": 0.4}))
		"toucan_face":
			parts.append(_p("face", "sphere", [1.9, 3.1, 3.9], [3.5, -0.3, 0], "#fff6dc", {"accent": "#ffd86a", "pattern": "mottle", "cell": 1.0, "amount": 0.4}))
		"bigbill":  # banded orange to red, black at the tip
			parts.append(_p("bill", "sphere", [3.4, 1.35, 1.35], [6.6, -0.9, 0], "#ffa02e", {"rot": [0, 0, -10], "accent": "#ff6a2a", "pattern": "bands", "cell": 1.3, "amount": 0.7}))
			parts.append(_p("bill_tip", "sphere", [1.0, 0.85, 0.8], [2.7, -0.1, 0], "#2a2430", {"parent": "bill"}))
			parts.append(_p("bill_low", "sphere", [2.3, 0.6, 1.0], [-0.6, -1.0, 0], "#ffd24a", {"parent": "bill", "accent": "#e89a2a", "pattern": "bands", "cell": 0.9, "amount": 0.4}))
		"belly_warm":
			parts.append(_p("belly", "sphere", [2.4, 3.0, 3.8], [3.1, -1.6, 0], "#ff9a5c", {"accent": "#ffe0c0", "pattern": "mottle", "cell": 0.7, "amount": 0.4}))
		"wings_butterfly":  # two pairs, eyespots and all
			for w: Array in [["wing_j", 1.8, "#ff8ad0", "#8a3ac8", [3.6, 4.0], 25.0], ["wing_k", -1.4, "#ffc04a", "#e0508a", [2.5, 2.8], 65.0]]:
				parts.append(_p(w[0], "sphere", [0.5, 0.5, 0.5], [-2.2, w[1], 4.0], "#5a3a7a", {"mirror": true}))
				parts.append(_p(str(w[0]) + "_w", "sphere", [0.35, w[4][0], w[4][1]], [0, 2.0 if w[1] > 0 else -0.9, 3.2 if w[1] > 0 else 2.3], w[2], {"parent": w[0], "rot": [-w[5], 0, 0], "accent": w[3], "pattern": "bands", "cell": 1.1, "amount": 0.55}))
				parts.append(_p(str(w[0]) + "_s", "sphere", [0.45, 1.25, 1.25], [0.02, 0.5, 0.5], "#8af0ff", {"parent": str(w[0]) + "_w", "accent": "#3a7ae0", "pattern": "bands", "cell": 0.5, "amount": 0.5}))
		"wings_feather":  # white wings, three long feathers each
			parts.append(_p("wing_j", "sphere", [0.8, 1.1, 1.1], [-1.4, 1.6, 4.6], "#ffffff", {"mirror": true, "accent": "#ffc8e6"}))
			for i in 3:
				parts.append(_p("plume%d" % i, "sphere", [0.45, 0.95, 3.3 - i * 0.6], [-0.3 * i, 1.5 - 1.25 * i, 2.5 - i * 0.45], ["#ffffff", "#ffe4f4", "#e4e0ff"][i], {"parent": "wing_j", "rot": [-42.0 + 20.0 * i, 0, 0], "accent": "#ffb8e0", "pattern": "bands", "cell": 0.9, "amount": 0.35}))
		"mane_rainbow":
			for i in 6:
				var a := deg_to_rad(62.0 + 24.0 * i)
				var at := Vector3(BODY.x * cos(a), BODY.y * sin(a), 0) * 0.98
				parts.append(_p("lock%d" % i, "sphere", [1.25, 1.55, 1.15], at, ["#ff7a9a", "#ffb05a", "#ffe46a", "#8ae08a", "#7ab8ff", "#c08aff"][i], {"rot": [0, 0, rad_to_deg(a) - 90.0], "accent": "#ffffff", "pattern": "bands", "cell": 0.6, "amount": 0.3}))
		"eagle_head":  # white feathers over its head, and a stern brow
			parts.append(_p("hood", "sphere", [5.35, 3.6, 5.3], [0.2, 1.9, 0], "#fbf8f0", {"accent": "#d8d0c0", "pattern": "scales", "cell": 1.0, "amount": 0.35}))
			parts.append(_p("brow", "sphere", [0.45, 0.35, 1.25], _surf(2.2, 2.15, 1.0, 0.35), "#e0b040", {"mirror": true, "rot": [-16, 0, 0], "accent": "#a87420"}))
			for i in 3:
				parts.append(_p("nape%d" % i, "cone", [0.9, 2.0, 0.8], [-3.6, 3.2 - i * 1.5, 0], "#fbf8f0", {"rot": [0, 0, 70 + i * 18], "accent": "#d8d0c0", "pattern": "grain", "cell": 0.5}))
		"horns_curl":  # a ram's, curled back round
			parts.append(_p("horn", "limb", [0.95, 0.85, 2.4], [-0.2, 3.7, 2.2], "#c8a878", {"mirror": true, "rot": _rot_to(-Vector3(-0.5, 0.9, 0.45)), "accent": "#8a6a42", "pattern": "bands", "cell": 0.6, "amount": 0.55}))
			parts.append(_p("horn_b", "limb", [0.85, 0.65, 2.2], [-1.3, 5.7, 3.3], "#c8a878", {"mirror": true, "rot": _rot_to(-Vector3(-0.7, -0.5, 0.45)), "accent": "#8a6a42", "pattern": "bands", "cell": 0.6, "amount": 0.55}))
			parts.append(_p("horn_c", "limb", [0.65, 0.25, 2.0], [-2.8, 4.7, 4.2], "#c8a878", {"mirror": true, "rot": _rot_to(-Vector3(0.7, -0.75, 0.3)), "accent": "#8a6a42", "pattern": "bands", "cell": 0.6, "amount": 0.55}))
		"beard":
			parts.append(_p("beard", "cone", [0.8, 2.4, 1.0], [4.4, -2.8, 0], "#fffaf0", {"rot": [180, 0, 8], "accent": "#c8b898", "pattern": "grain", "cell": 0.4, "amount": 0.5}))
		"patches":  # a dairy cow's
			for w: Array in [[3.0, 2.2, 1.0, 2.0, 1.7, false], [-3.4, 1.6, -1.0, 2.3, 1.9, false], [2.6, -0.4, -1.0, 2.2, 2.4, false], [-4.6, -1.2, 1.0, 1.3, 1.5, false], [0.4, 3.9, -1.0, 1.8, 1.5, false]]:
				var at := _surf(w[0], w[1], w[2], -0.1)
				parts.append(_p("patch%d" % parts.size(), "sphere", [w[3], 0.3, w[4]], at, "#3a3038", {"rot": _rot_to(_normal(at)), "accent": "#5a4a52", "pattern": "speckle", "cell": 0.5, "amount": 0.3}))
		"bell":
			parts.append(_p("collar", "ring", [4.35, 0.55, 4.7], [0, -2.9, 0], "#c8443a", {"accent": "#8a2a22", "pattern": "bands", "cell": 0.5, "amount": 0.3}))
			parts.append(_p("bell", "sphere", [0.95, 1.05, 1.0], [4.5, -3.6, 0], GOLD, {"metal": true, "accent": "#9a6410", "pattern": "bands", "cell": 0.5, "amount": 0.3}))
		"mane_short":
			for i in 5:
				var a := deg_to_rad(64.0 + 24.0 * i)
				parts.append(_p("bristle%d" % i, "cone", [0.9, 2.0, 0.7], Vector3(BODY.x * cos(a), BODY.y * sin(a), 0) * 0.94, "#4a4660", {"rot": [0, 0, rad_to_deg(a) - 90.0], "accent": "#2a2638", "pattern": "grain", "cell": 0.4}))
		"spikes_all":
			for w: Array in [[0, 62, false], [55, 40, true], [115, 40, true], [180, 55, false], [90, 76, true], [72, 4, true], [112, 4, true], [150, 12, true], [70, -30, true], [125, -30, true], [180, 10, false]]:
				var at := _dir(w[0], w[1], -0.3)
				parts.append(_p("spike%d" % parts.size(), "cone", [0.55, 1.7, 0.55], at, "#fff0c0", {"mirror": w[2], "rot": _rot_to(_normal(at)), "accent": "#e89a3a", "pattern": "bands", "cell": 0.6, "amount": 0.5}))
			parts.append(_p("tail_b", "sphere", [1.5, 1.7, 0.4], [-6.0, 0, 0], "#ffa84a", {"accent": "#e0702a", "pattern": "bands", "cell": 0.5, "amount": 0.4}))
		"curl_tail":  # down behind it and curled up at the end
			parts.append(_p("tail_b", "limb", [1.5, 1.1, 3.0], [-3.8, -1.6, 0], body, {"rot": [0, 0, -60], "accent": "#ffd86a", "pattern": "bands", "cell": 0.8, "amount": 0.5}))
			parts.append(_p("tail_c", "limb", [1.1, 0.8, 2.0], [0, -2.8, 0], body, {"parent": "tail_b", "rot": [0, 0, -75], "accent": "#ffd86a", "pattern": "bands", "cell": 0.8, "amount": 0.5}))
			parts.append(_p("tail_d", "limb", [0.8, 0.5, 1.6], [0, -1.9, 0], body, {"parent": "tail_c", "rot": [0, 0, -85], "accent": "#ffd86a", "pattern": "bands", "cell": 0.8, "amount": 0.5}))
		"crest_fin":
			for i in 5:
				var a := deg_to_rad(58.0 + 27.0 * i)
				parts.append(_p("fin%d" % i, "sphere", [0.9, 1.9, 0.4], Vector3(BODY.x * cos(a), BODY.y * sin(a), 0) * 1.08, "#ffd86a", {"rot": [0, 0, rad_to_deg(a) - 90.0], "accent": "#ff8a5a", "pattern": "bands", "cell": 0.5, "amount": 0.5}))
			parts.append(_p("flipper", "sphere", [1.3, 1.2, 0.35], [-0.6, 0.2, 5.6], "#ffe49a", {"rot": [0, 30, 0], "mirror": true, "accent": "#ff8a5a", "pattern": "bands", "cell": 0.5, "amount": 0.5}))
		"snout_tube":
			parts.append(_p("tube", "limb", [1.15, 0.8, 3.0], [4.2, -0.9, 0], body, {"rot": [0, 0, 82], "accent": "#ffd86a", "pattern": "bands", "cell": 0.8, "amount": 0.45}))
			parts.append(_p("tube_end", "ring", [0.85, 0.35, 0.85], [7.2, -1.3, 0], "#ff7aa8", {"rot": [0, 0, 90]}))
		"wingcase":  # a dark head, and the wing cases' seam and spots
			parts.append(_p("seam", "sphere", [5.3, 4.95, 0.3], [-0.5, 0.1, 0], "#2a2030", {}))
			parts.append(_p("shell_front", "sphere", [1.6, 3.9, 4.6], [3.55, -0.1, 0], "#ffd9b8", {"accent": "#ffb890", "pattern": "mottle", "cell": 0.9, "amount": 0.3}))
			parts.append(_p("shell_edge", "ring", [3.9, 0.5, 4.55], [3.0, -0.1, 0], "#2a2030", {"rot": [0, 0, 90]}))
			for w: Array in [[2.4, 3.3, -1.0], [4.4, 1.2, -1.0], [2.2, 0.9, -1.0], [3.8, -1.7, -1.0], [2.6, 3.6, 1.0]]:
				var at := _surf(w[0], w[1], w[2], -0.06)
				parts.append(_p("dot%d" % parts.size(), "sphere", [1.0, 0.25, 0.95], at, "#2a2030", {"mirror": true, "rot": _rot_to(_normal(at)), "accent": "#4a3a50"}))
		"leaves":
			parts.append(_stem(3.6))
			parts.append(_p("leaf", "sphere", [1.1, 0.42, 2.5], [0, 8.0, 2.4], LEAF, {"rot": [-28, 0, 0], "mirror": true, "accent": "#2f6a2a", "pattern": "bands", "cell": 0.9, "amount": 0.35}))
		"flower":
			parts.append(_stem(2.8))
			for pp: Array in [["petal_s", [0.2, 7.6, 1.5], true], ["petal_t", [0.2, 9.1, 0], false], ["petal_b", [0.2, 6.1, 0], false]]:
				parts.append(_p(pp[0], "sphere", [0.55, 1.1, 1.1], pp[1], BONE, {"mirror": pp[2], "accent": "#f0c0d0", "pattern": "mottle", "cell": 0.7, "amount": 0.35}))
			parts.append(_p("flower_mid", "sphere", [0.7, 0.85, 0.85], [0.6, 7.6, 0], GOLD, {"accent": "#c8781a", "pattern": "speckle", "cell": 0.4, "amount": 0.4}))
		"bigleaf":
			parts.append(_stem(2.8, -12.0))
			parts.append(_p("leaf", "sphere", [1.4, 0.55, 3.6], [0, 7.6, 2.8], "#4fbf5a", {"rot": [-30, 0, 0], "accent": "#2a7a3a", "pattern": "bands", "cell": 1.0, "amount": 0.35}))
			parts.append(_p("leaf_rib", "box", [0.3, 0.25, 3.4], [0, 0.42, 0], "#2a8a3a", {"parent": "leaf"}))
		"toadstool":
			parts.append(_p("cap", "sphere", [6.0, 3.0, 6.0], [0, 4.4, 0], "#8a5a3a", {"accent": "#5a3422", "pattern": "mottle", "cell": 2.0, "amount": 0.35}))
			parts.append(_p("gills", "cyl", [5.5, 0.5, 5.5], [0, 4.2, 0], "#e6d4b0", {"accent": "#b8a078", "pattern": "bands", "cell": 0.45, "amount": 0.5}))
			for dd: Array in [["dot1", Vector3(2.6, 6.95, 1.8), true], ["dot2", Vector3(-1.2, 6.8, 3.4), true], ["dot3", Vector3(0.4, 7.35, 0), false]]:
				var q: Vector3 = dd[1]
				parts.append(_p(dd[0], "sphere", [0.75, 0.32, 0.75], q, "#e6c898", {"mirror": dd[2], "accent": "#c8a070",
					"rot": _rot_to(Vector3(q.x / 36.0, (q.y - 4.4) / 9.0, q.z / 36.0))}))
		"acorn":
			parts.append(_p("cap", "sphere", [5.8, 2.6, 5.8], [0, 4.3, 0], "#8a5a2a", {"accent": "#5a3a1a", "pattern": "scales", "cell": 0.9, "amount": 0.55}))
			parts.append(_p("cap_rim", "ring", [5.5, 0.45, 5.5], [0, 3.5, 0], "#6a4220", {"accent": "#4a2a10"}))
			parts.append(_p("stalk", "limb", [0.45, 0.32, 2.0], [0, 6.6, 0], "#5a3a1a", {"rot": [180, 0, -25]}))
		"bow":
			parts.append(_p("bow_loop", "sphere", [0.8, 1.7, 2.2], [0.4, 5.4, 2.2], "#d8484a", {"rot": [-25, 0, 0], "mirror": true, "accent": "#8a2030", "pattern": "bands", "cell": 0.6, "amount": 0.3}))
			parts.append(_p("bow_knot", "sphere", [0.9, 1.0, 1.0], [0.9, 5.2, 0], "#ff8a7a", {"accent": "#c84a4a"}))
		"comb":  # a chick's: three red bumps along the top of its head
			for cc: Array in [["comb1", [1.6, 5.2, 0]], ["comb2", [0.0, 5.8, 0]], ["comb3", [-1.6, 5.2, 0]]]:
				parts.append(_p(cc[0], "sphere", [1.2, 1.3, 0.9], cc[1], "#e8343a", {"accent": "#a81a22", "pattern": "mottle", "cell": 0.5, "amount": 0.3}))
		"crown":
			parts.append(_p("crown", "cyl", [3.9, 1.4, 4.1], [0, 5.0, 0], GOLD, {"metal": true, "accent": "#9a6410", "pattern": "bands", "cell": 0.5, "amount": 0.3}))
			for cc: Array in [["crown_pt1", [3.6, 5.4, 0], false], ["crown_pt2", [1.1, 5.4, 3.7], true], ["crown_pt3", [-3.0, 5.4, 2.3], true]]:
				parts.append(_p(cc[0], "cone", [0.75, 2.2, 0.75], cc[1], GOLD, {"mirror": cc[2], "metal": true, "accent": "#9a6410"}))
			parts.append(_p("crown_gem", "sphere", [0.45, 0.6, 0.6], [3.95, 5.0, 0], "#e2453c", {"accent": "#8a1a1a"}))
			parts.append(_p("crown_gem2", "sphere", [0.45, 0.5, 0.5], [1.25, 5.0, 3.85], "#3a8ae0", {"mirror": true, "accent": "#1a4a8a"}))
		"beanie":
			parts.append(_p("cap", "sphere", [4.6, 3.4, 4.9], [0, 4.0, 0], "#3f6fbf", {"accent": "#2a4a8a", "pattern": "bands", "cell": 0.7, "amount": 0.4}))
			parts.append(_p("cuff", "ring", [4.4, 0.9, 4.7], [0, 3.3, 0], BONE, {"accent": "#c8c0b0", "pattern": "bands", "cell": 0.4, "amount": 0.4}))
			parts.append(_p("pompom", "sphere", [1.6, 1.6, 1.6], [0, 7.6, 0], BONE, {"accent": "#c8bca8", "pattern": "mottle", "cell": 0.5, "amount": 0.5}))
		"startop":
			parts.append(_stem(1.8))
			parts.append(_p("star_top", "prism", [0.8], [0, 8.2, 0], GOLD, {"points": _star4(2.6), "rot": [0, 90, 0], "accent": "#c8781a", "pattern": "bands", "cell": 0.6, "amount": 0.3}))
		"berries":
			parts.append(_p("leaf", "sphere", [0.9, 0.4, 1.8], [0, 6.4, -1.8], LEAF, {"rot": [20, 0, 0], "accent": "#2f6a2a", "pattern": "bands", "cell": 0.6}))
			for bb: Array in [["berry1", [0.6, 5.9, -1.1]], ["berry2", [0.2, 6.9, 0.7]], ["berry3", [0.8, 5.3, 1.5]]]:
				parts.append(_p(bb[0], "sphere", [1.0, 1.0, 1.0], bb[1], "#c8384a", {"accent": "#7a1a2a", "pattern": "speckle", "cell": 0.4, "amount": 0.25}))
		"babysprout":
			parts.append(_stem(4.0))
			parts.append(_p("leaf", "sphere", [0.55, 0.3, 1.3], [0, 8.4, 1.2], LEAF, {"rot": [-25, 0, 0], "mirror": true, "accent": "#2f6a2a"}))
		"crystal":
			for gg: Array in [["crystal1", [0.9, 3.4, 0.9], [0, 4.0, -2.0], -14, "#c0e0ff"], ["crystal2", [1.0, 5.4, 1.0], [0, 4.0, 0], 0, "#a0d0ff"],
					["crystal3", [0.9, 4.0, 0.9], [0, 4.0, 2.0], 14, "#80c0ff"]]:
				parts.append(_p(gg[0], "gem", gg[1], gg[2], gg[4], {"rot": [gg[3], 0, 0], "accent": "#5a7ad0", "pattern": "facets", "cell": 0.8, "amount": 0.5}))
		"unihorn":
			parts.append(_p("horn", "cone", [1.1, 5.0, 1.1], [1.0, 4.0, 0], "#ffd8e8", {"rot": [0, 0, -14], "accent": "#e0a0c0", "pattern": "bands", "cell": 0.5, "amount": 0.45}))
		"witchhat":
			parts.append(_p("brim", "cyl", [6.2, 0.45, 6.4], [0, 4.5, 0], "#5a3a8a", {"accent": "#3a2060", "pattern": "mottle", "cell": 1.2}))
			parts.append(_p("hat", "cone", [3.0, 6.4, 3.1], [0, 4.6, 0], "#5a3a8a", {"rot": [0, 0, 10], "accent": "#3a2060", "pattern": "bands", "cell": 1.0, "amount": 0.35}))
			parts.append(_p("hat_band", "cyl", [3.0, 0.8, 3.1], [0, 5.3, 0], GOLD, {"accent": "#9a6410", "metal": true}))
		"antlers":
			parts.append(_p("antler", "limb", [0.5, 0.3, 4.2], [0, 3.6, 2.0], "#8a5a2a", {"rot": [-140, 0, 0], "mirror": true, "accent": "#5a3a1a", "pattern": "grain", "cell": 0.8}))
			parts.append(_p("antler_b", "limb", [0.4, 0.22, 2.2], [0, 6.2, 3.4], "#8a5a2a", {"rot": [-172, 0, 0], "mirror": true, "accent": "#5a3a1a"}))
			parts.append(_p("antler_c", "limb", [0.35, 0.2, 1.8], [0, 6.6, 4.8], "#8a5a2a", {"rot": [-120, 0, 0], "mirror": true, "accent": "#5a3a1a"}))
		"snailshell":
			parts.append(_p("shell", "sphere", [3.6, 3.4, 4.4], [-1.4, 4.4, 0], "#ff9a7a", {"accent": "#8a3a2a", "pattern": "bands", "cell": 1.0, "amount": 0.4}))
			parts.append(_p("swirl", "ring", [2.4, 0.32, 2.4], [-1.4, 4.6, 4.0], "#8a3a2a", {"rot": [90, 0, 0], "mirror": true}))
			parts.append(_p("swirl_in", "ring", [1.1, 0.3, 1.1], [-1.2, 4.9, 4.3], "#8a3a2a", {"rot": [90, 0, 0], "mirror": true}))
		"feather":
			parts.append(_p("feather", "sphere", [0.55, 3.4, 1.2], [-0.4, 7.6, 1.0], "#7ac8f0", {"rot": [-18, 0, -14], "accent": "#2a6aa8", "pattern": "bands", "cell": 0.5, "amount": 0.45}))
		"petals":
			parts.append(_stem(2.6))
			for pp: Array in [["petal_a", [0.3, 9.3, 0], false], ["petal_b", [0.3, 8.13, 1.62], true], ["petal_c", [0.3, 6.22, 1.0], true]]:
				parts.append(_p(pp[0], "sphere", [0.5, 1.1, 1.1], pp[1], "#ffb0d8", {"mirror": pp[2], "accent": "#e070a8", "pattern": "mottle", "cell": 0.6}))
			parts.append(_p("flower_mid", "sphere", [0.6, 0.8, 0.8], [0.6, 7.6, 0], GOLD, {"accent": "#c8781a", "pattern": "speckle", "cell": 0.4}))
		"ears_pointy", "ears_dark":
			parts.append(_p("ear", "cone", [1.4, 3.4, 1.0], [0, 3.4, 2.9], body if tok == "ears_pointy" else dark, {"rot": [20, 0, 0], "mirror": true, "accent": dark, "pattern": "mottle", "cell": 1.0, "amount": 0.3}))
			parts.append(_p("ear_in", "cone", [0.75, 2.2, 0.35], [0.55, 0.3, 0], PINK, {"parent": "ear", "accent": "#c87888"}))
		"ears_long":
			parts.append(_p("ear", "sphere", [0.95, 3.4, 1.25], [0, 7.4, 2.0], body, {"rot": [12, 0, 0], "mirror": true, "accent": dark, "pattern": "mottle", "cell": 1.0, "amount": 0.25}))
			parts.append(_p("ear_in", "sphere", [0.4, 2.6, 0.7], [0.65, 0.2, 0], PINK, {"parent": "ear", "accent": "#c87888"}))
		"ears_round", "ears_fluffy", "ears_big", "ears_round_dark":
			var r: float = {"ears_round": 1.6, "ears_fluffy": 2.2, "ears_big": 2.6, "ears_round_dark": 1.7}[tok]
			var col := "#2a2430" if tok == "ears_round_dark" else body
			var inner: String = {"ears_round_dark": "#4a4050", "ears_fluffy": "#e8e0e8"}.get(tok, PINK)
			parts.append(_p("ear", "sphere", [r * 0.55, r, r], [0, 4.0, 4.0 + (r - 1.6) * 0.5], col, {"rot": [35, 0, 0], "mirror": true, "accent": mix(col, SHADE, 0.4),
				"pattern": "speckle" if tok == "ears_fluffy" else "mottle", "cell": 0.5, "amount": 0.45}))
			parts.append(_p("ear_in", "sphere", [r * 0.3, r * 0.6, r * 0.6], [r * 0.32, 0, 0], inner, {"parent": "ear", "accent": mix(inner, SHADE, 0.3)}))
		"ears_floppy":
			parts.append(_p("ear", "sphere", [0.8, 2.8, 1.4], [0, 2.0, 5.0], dark, {"rot": [-15, 0, 0], "mirror": true, "accent": mix(dark, INK, 0.3), "pattern": "mottle", "cell": 0.8}))
		"ears_side":
			parts.append(_p("ear", "sphere", [0.9, 0.95, 2.0], [0, 2.4, 5.9], body, {"rot": [18, 0, 0], "mirror": true, "accent": dark}))
			parts.append(_p("ear_in", "sphere", [0.35, 0.6, 1.2], [0.5, 0, 0.2], PINK, {"parent": "ear", "accent": "#c87888"}))
		"frogeyes":
			parts.append(_p("eye_bump", "sphere", [1.8, 1.7, 1.8], [0.6, 4.3, 2.5], body, {"mirror": true, "accent": dark, "pattern": "scales", "cell": 0.8, "amount": 0.3}))
		"horns":
			parts.append(_p("horn", "cone", [0.85, 3.4, 0.85], [-0.4, 3.6, 2.4], BONE, {"rot": [25, 0, 0], "mirror": true, "accent": "#a89878", "pattern": "bands", "cell": 0.5, "amount": 0.35}))
		"wings_small", "wings_bat", "wings_bug":
			var col: String = {"wings_small": dark, "wings_bat": "#4a2f6a", "wings_bug": "#e6f4ff"}[tok]
			var acc: String = {"wings_small": mix(dark, INK, 0.3), "wings_bat": "#2a1a40", "wings_bug": "#a0c8e8"}[tok]
			parts.append(_p("wing_j", "sphere", [0.6, 0.6, 0.6], [-1.6, 1.4, 4.6], col, {"mirror": true, "accent": acc}))
			parts.append(_p("wing", "sphere", [0.4, 1.9, 2.6], [0, 0.6, 2.0], col, {"parent": "wing_j", "rot": [-30, 0, 0], "accent": acc, "pattern": "bands", "cell": 0.6, "amount": 0.45}))
			if tok != "wings_bug":
				parts.append(_p("wing_lobe", "sphere", [0.35, 1.1, 1.5], [0, -1.1, 1.4], col, {"parent": "wing", "accent": acc, "pattern": "bands", "cell": 0.6}))
		"antenna":
			parts.append(_p("antenna", "limb", [0.28, 0.22, 3.0], [0, 4.3, 0], "#7a8296", {"rot": [180, 0, 0], "metal": true, "accent": "#4a4f66"}))
			parts.append(_p("orb", "sphere", [0.95, 0.95, 0.95], [0, 7.7, 0], "#ff5a4a", {"glow": true}))
		"antennae":
			parts.append(_p("feeler", "limb", [0.22, 0.16, 3.4], [0.6, 4.0, 1.3], INK, {"rot": [-155, 0, 0], "mirror": true}))
			parts.append(_p("feeler_tip", "sphere", [0.75, 0.75, 0.75], [0.6, 7.1, 2.7], GOLD, {"mirror": true, "accent": "#9a6410"}))
		"bolts":
			parts.append(_p("bolt", "cyl", [0.85, 0.9, 0.85], [0, 0, 5.5], "#7a8296", {"rot": [90, 0, 0], "mirror": true, "metal": true, "accent": "#4a4f66", "pattern": "bands", "cell": 0.3}))
			parts.append(_p("panel", "box", [0.5, 2.2, 3.0], _surf(0, -1.6, 1.0, -0.1), "#a8b0c4", {"accent": "#5a6078", "pattern": "bands", "cell": 0.5, "metal": true}))
		"beak":
			parts.append(_p("beak", "cone", [0.75, 1.6, 1.1], [4.7, -0.4, 0], "#f2a83a", {"rot": [0, 0, -90], "accent": "#b06a1a", "pattern": "bands", "cell": 0.4, "amount": 0.3}))
		"bill":
			parts.append(_p("bill", "sphere", [1.5, 0.55, 1.7], [4.9, -0.9, 0], "#f2a83a", {"accent": "#b06a1a", "pattern": "bands", "cell": 0.4, "amount": 0.25}))
		"belly":
			parts.append(_p("belly", "sphere", [2.4, 3.0, 3.6], [3.1, -1.2, 0], BONE, {"accent": "#c8c0b0", "pattern": "speckle", "cell": 0.6, "amount": 0.25}))
		"stripes":
			for i in 3:
				var az := -28.0 + 28.0 * i
				parts.append(_p("stripe%d" % i, "sphere", [_reach(az) + 0.08, BODY.y + 0.06, 0.42], [0, 0, 0], dark, {"rot": [0, az, 0], "accent": mix(dark, INK, 0.3)}))
		"tentacles":
			for i in 3:
				var a := deg_to_rad(30.0 + 60.0 * i)
				var at := Vector3(3.0 * cos(a), -3.2, 3.0 * sin(a))
				parts.append(_p("tent%d" % i, "limb", [1.0, 0.45, 2.8], at, body, {"mirror": true, "rot": _rot_to(-Vector3(0.45 * cos(a), -1.0, 0.45 * sin(a))),
					"accent": dark, "pattern": "bands", "cell": 0.6, "amount": 0.3}))
		"spikes_back":
			var col := mix(dark, INK, 0.15)
			for i in 5:
				var a := deg_to_rad(70.0 + 25.0 * i)
				var q := Vector3(BODY.x * cos(a), BODY.y * sin(a), 0) * 0.93
				parts.append(_p("spike%d" % i, "cone", [0.8, 2.2, 0.8], q, col, {"rot": _rot_to(_normal(q)), "accent": mix(col, INK, 0.3), "pattern": "bands", "cell": 0.4, "amount": 0.3}))
			for i in 3:
				var a := deg_to_rad(95.0 + 32.0 * i)
				var k := sqrt(1.0 - pow(2.4 / BODY.z, 2))
				var q := Vector3(BODY.x * cos(a) * k, BODY.y * sin(a) * k, 2.4) * 0.95
				parts.append(_p("spikes%d" % i, "cone", [0.6, 1.6, 0.6], q, col, {"mirror": true, "rot": _rot_to(_normal(q)), "accent": mix(col, INK, 0.3)}))
		"muzzle":
			parts.append(_p("muzzle", "sphere", [1.6, 1.5, 2.4], [3.9, -1.6, 0], mix(body, "#ffffff", 0.5), {"accent": body, "pattern": "mottle", "cell": 0.8, "amount": 0.3}))
			parts.append(_p("nose", "sphere", [0.6, 0.5, 0.75], [5.45, -0.9, 0], "#3a2a2a", {"accent": "#140a0e"}))
		"tufts":
			parts.append(_p("ear", "cone", [0.85, 2.6, 0.75], [0, 3.8, 2.7], dark, {"rot": [28, 0, 0], "mirror": true, "accent": mix(dark, INK, 0.3), "pattern": "grain", "cell": 0.5}))
		"drips":
			parts.append(_p("drip1", "limb", [0.9, 0.55, 2.4], _surf(-3.9, -1.0, 1.0, -0.3), body, {"accent": dark}))
			parts.append(_p("drip2", "limb", [0.7, 0.45, 1.8], _surf(3.4, -2.2, -1.0, -0.3), body, {"accent": dark}))
			parts.append(_p("shine", "sphere", [0.6, 0.9, 1.3], _surf(-1.6, 2.6, 1.0, -0.25), mix(body, "#ffffff", 0.7), {"glow": true}))
		"stem":
			parts.append(_p("stem", "limb", [0.85, 0.65, 2.4], [0, 4.3, 0], "#4a6a2a", {"rot": [180, 0, -14], "accent": "#2a4a1a", "pattern": "grain", "cell": 0.6}))
			parts.append(_p("leaf", "sphere", [0.8, 0.3, 1.4], [0, 6.0, 1.2], LEAF, {"rot": [-25, 0, 0], "accent": "#2f6a2a"}))
		"ribs":
			for i in 4:
				var az := 45.0 * i
				parts.append(_p("rib%d" % i, "sphere", [_reach(az) + 0.06, BODY.y + 0.05, 0.34], [0, 0, 0], dark, {"rot": [0, az, 0], "accent": mix(dark, INK, 0.3)}))
		"spines":
			var spots := [[-3.0, 1.0, 1.0], [3.0, 0.0, 1.0], [-1.0, 3.2, 1.0], [2.0, -2.4, 1.0], [-2.0, 1.5, -1.0], [2.5, -1.0, -1.0], [0.5, 2.6, -1.0]]
			for i in spots.size():
				var s: Array = spots[i]
				var q := _surf(s[0], s[1], s[2], -0.1)
				parts.append(_p("spine%d" % i, "cone", [0.18, 1.0, 0.18], q, BONE, {"rot": _rot_to(_normal(q)), "accent": "#a89878"}))
		"topflower":
			parts.append(_p("bloom", "sphere", [1.0, 0.9, 1.0], [0, 5.0, 0], "#e85a8a", {"accent": "#a0285a", "pattern": "mottle", "cell": 0.5}))
			for tt: Array in [["bloom1", [1.0, 5.1, 0], false], ["bloom2", [0, 5.1, 1.0], true], ["bloom3", [-1.0, 5.1, 0], false]]:
				parts.append(_p(tt[0], "sphere", [0.6, 0.35, 0.6], tt[1], "#ff8ab0", {"mirror": tt[2], "accent": "#c84a7a"}))
		"scarf":
			parts.append(_p("scarf", "ring", [4.45, 0.95, 4.8], [0, -2.6, 0], "#c8443a", {"accent": "#8a2a22", "pattern": "bands", "cell": 0.6, "amount": 0.4}))
			parts.append(_p("scarf_tail", "box", [0.7, 2.6, 1.3], [2.6, -4.0, 3.6], "#c8443a", {"rot": [0, -30, 10], "accent": "#8a2a22", "pattern": "bands", "cell": 0.6, "amount": 0.4}))
		"nose_carrot":
			parts.append(_p("carrot", "cone", [0.6, 2.6, 0.6], [4.7, -0.9, 0], "#f28a2a", {"rot": [0, 0, -90], "accent": "#b0581a", "pattern": "bands", "cell": 0.45, "amount": 0.4}))
		"sparkles":
			parts.append(_p("spark1", "prism", [0.3], [0.5, 5.6, -5.2], "#fff4a0", {"points": _star4(1.4), "rot": [0, 90, 0], "glow": true}))
			parts.append(_p("spark2", "prism", [0.3], [0.5, 2.8, 5.0], "#fff4a0", {"points": _star4(1.0), "rot": [0, 90, 0], "glow": true}))
		"snout_pink", "snout":
			parts.append(_p("snout", "cyl", [1.0, 1.2, 1.4], [5.0, -1.0, 0], "#e3a0b4", {"rot": [0, 0, 90], "accent": "#b06a84", "pattern": "mottle", "cell": 0.5, "amount": 0.25}))
			parts.append(_p("nostril", "sphere", [0.25, 0.35, 0.3], [5.62, -1.0, 0.45], "#7a3a4a", {"mirror": true}))
		"cheeks_big":
			parts.append(_p("cheek_puff", "sphere", [1.5, 1.4, 1.8], [3.3, -1.6, 3.9], mix(body, "#ffffff", 0.4), {"mirror": true, "accent": body, "pattern": "mottle", "cell": 0.7}))
			parts.append(_p("blush", "sphere", [0.4, 0.5, 0.8], [4.55, -1.4, 3.6], cheek, {"mirror": true, "accent": mix(cheek, "#ffffff", 0.3)}))
		"eyepatch":
			parts.append(_p("patch", "sphere", [0.75, 1.45, 1.55], _surf(2.1, 0.4, 1.0, -0.45), "#2a2430", {"rot": [-22, 0, 0], "mirror": true, "accent": "#4a4050", "pattern": "speckle", "cell": 0.4}))
		"nose_big":
			parts.append(_p("nose", "sphere", [1.0, 1.25, 1.45], [5.0, -0.8, 0], "#3a3440", {"accent": "#1a1420", "pattern": "speckle", "cell": 0.4, "amount": 0.3}))
		"wool":
			var puffs := [[0.0, 85.0, false], [0.0, 50.0, false], [70.0, 50.0, true], [140.0, 50.0, true], [180.0, 50.0, false], [100.0, 15.0, true], [160.0, 15.0, true]]
			for i in puffs.size():
				var w: Array = puffs[i]
				parts.append(_p("wool%d" % i, "sphere", [1.9, 1.7, 1.9], _dir(w[0], w[1], 0.2), BONE, {"mirror": w[2], "accent": "#c8bca8", "pattern": "mottle", "cell": 0.6, "amount": 0.45}))
		"face":
			parts.append(_p("face", "sphere", [1.5, 2.7, 3.4], [3.9, -0.5, 0], mix(body, "#ffe0c0", 0.5), {"accent": body, "pattern": "mottle", "cell": 0.8, "amount": 0.25}))
		"mane":
			for i in 5:
				var a := deg_to_rad(90.0 - 30.0 * i)
				var q := Vector3(-0.6, (BODY.y + 0.1) * sin(a), (BODY.z + 0.1) * cos(a)) * 0.93
				parts.append(_p("mane%d" % i, "cone", [1.3, 2.6, 1.0], q, "#c8783a", {"mirror": i > 0, "rot": _rot_to(Vector3(0, sin(a), cos(a))), "accent": "#8a4a1a", "pattern": "grain", "cell": 0.5}))
				var a2 := deg_to_rad(75.0 - 30.0 * i)
				var q2 := Vector3(-2.4, (BODY.y - 0.4) * sin(a2), (BODY.z - 0.4) * cos(a2)) * 0.93
				parts.append(_p("maneb%d" % i, "cone", [1.1, 2.2, 0.9], q2, "#b0662e", {"mirror": true, "rot": _rot_to(Vector3(-0.4, sin(a2), cos(a2))), "accent": "#7a3a14"}))
		"tuft":
			parts.append(_p("tuft", "cone", [0.65, 2.2, 0.65], [0.4, 4.3, 0], body, {"rot": [0, 0, 14], "accent": dark}))
		"mask", "mask_white":
			var col := "#2a2430" if tok == "mask" else BONE
			parts.append(_p("mask", "sphere", [1.0, 1.45, 4.1], [4.4, 0.45, 0], col, {"accent": mix(col, SHADE, 0.4), "pattern": "speckle", "cell": 0.5, "amount": 0.25}))
		"shell_back":
			parts.append(_p("shell", "sphere", [4.2, 2.9, 4.8], [-1.6, 2.6, 0], "#5a8a3a", {"accent": "#2a4a1a", "pattern": "scales", "cell": 1.3, "amount": 0.55}))
			parts.append(_p("shell_rim", "ring", [4.0, 0.4, 4.6], [-1.6, 1.2, 0], "#3a6a2e", {"accent": "#1a3a14"}))
		"spots":
			var where := [[3.0, 2.2, -1.0], [-2.2, 1.0, -1.0], [4.6, 0.4, 1.0], [0.0, 3.4, -1.0]]
			for i in where.size():
				var s: Array = where[i]
				var q := _surf(s[0], s[1], s[2], -0.05)
				parts.append(_p("spot%d" % i, "sphere", [0.7, 0.22, 0.6], q, BONE, {"rot": _rot_to(_normal(q)), "accent": "#c8bca8"}))
		"whiskers":
			parts.append(_p("whisk1", "limb", [0.1, 0.07, 2.6], [4.6, -1.3, 2.0], INK, {"mirror": true, "rot": _rot_to(-Vector3(0.25, 0.12, 1.0))}))
			parts.append(_p("whisk2", "limb", [0.1, 0.07, 2.4], [4.6, -1.5, 2.0], INK, {"mirror": true, "rot": _rot_to(-Vector3(0.25, -0.25, 1.0))}))
		"flippers":
			parts.append(_p("flipper", "sphere", [1.5, 0.45, 1.1], [1.0, -2.6, 5.0], body, {"rot": [-38, 0, 0], "mirror": true, "accent": dark, "pattern": "mottle", "cell": 0.6}))
		"claws":
			parts.append(_p("claw", "sphere", [1.6, 1.4, 1.7], [1.6, 1.2, 6.2], body, {"mirror": true, "accent": dark, "pattern": "mottle", "cell": 0.6}))
			parts.append(_p("pincer", "sphere", [0.9, 0.5, 1.0], [1.2, 0.7, 0.2], body, {"parent": "claw", "rot": [0, 0, -25], "accent": dark}))
		"eyestalks":
			parts.append(_p("stalk", "limb", [0.42, 0.36, 2.6], [1.2, 3.8, 1.6], body, {"rot": [-162, 0, 0], "mirror": true, "accent": dark}))
			parts.append(_p("stalk_eye", "sphere", [0.7, 0.7, 0.7], [1.2, 6.3, 2.4], "#f4f0e4", {"mirror": true, "accent": "#a8a0a8"}))
			parts.append(_p("stalk_pupil", "sphere", [0.3, 0.4, 0.35], [0.5, 0, 0], INK, {"parent": "stalk_eye"}))
		"tiel_face":
			parts.append(_p("face", "sphere", [2.0, 2.6, 3.6], [3.3, 1.0, 0], "#f2dc72", {"accent": "#d8b040", "pattern": "mottle", "cell": 0.8}))
		"tiel_wings":
			parts.append(_p("wing_bar", "sphere", [1.3, 1.9, 1.1], [-0.4, -1.3, 4.9], "#f6f3ea", {"mirror": true, "accent": "#c8c0b0", "pattern": "bands", "cell": 0.5}))
		"tiel_crest":
			var crest := [[-0.7, 3.2, "#d8cf98"], [-0.1, 4.8, "#f2dc72"], [0.5, 3.9, "#e6da8a"], [1.0, 2.6, "#b8b2aa"]]
			for i in crest.size():
				var c: Array = crest[i]
				parts.append(_p("crest%d" % i, "limb", [0.42, 0.18, c[1]], [1.0, 4.3, c[0]], c[2], {"rot": _rot_to(-Vector3(-0.6, 0.85, float(c[0]) * 0.12)), "accent": mix(c[2], SHADE, 0.3)}))
		"tiel_cheeks":
			parts.append(_p("blush", "sphere", [0.45, 1.0, 1.2], _surf(2.9, -0.5, 1.0, -0.2), cheek, {"mirror": true, "accent": mix(cheek, "#8a3a1a", 0.3), "pattern": "mottle", "cell": 0.4}))
		"tiel_beak":
			parts.append(_p("beak", "cone", [0.6, 1.3, 0.75], [4.9, -0.3, 0], "#d6bcb6", {"rot": [0, 0, -105], "accent": "#8a6a64"}))
		"ears_droopy":  # a dozy llama's: one up, one flopped over
			parts.append(_p("ear_up", "sphere", [0.8, 3.0, 1.15], [0.3, 6.6, -2.5], body, {"rot": [-10, 0, 0], "accent": dark, "pattern": "mottle", "cell": 1.0, "amount": 0.25}))
			parts.append(_p("ear_up_in", "sphere", [0.35, 2.2, 0.6], [0.6, 0.1, 0], PINK, {"parent": "ear_up", "accent": "#c87888"}))
			parts.append(_p("ear_low", "sphere", [0.8, 2.0, 1.15], [0.3, 5.7, 2.7], body, {"rot": [18, 0, 0], "accent": dark, "pattern": "mottle", "cell": 1.0, "amount": 0.25}))
			parts.append(_p("ear", "sphere", [0.75, 1.0, 2.0], [0.4, 7.0, 4.6], body, {"rot": [38, 0, 0], "accent": dark, "pattern": "mottle", "cell": 1.0, "amount": 0.25}))
			parts.append(_p("ear_in", "sphere", [0.35, 0.55, 1.4], [0.55, 0, 0.1], PINK, {"parent": "ear", "accent": "#c87888"}))
		"blanket":  # a woven one over its back, in stripes
			for i in 5:
				var bx := -3.6 + i * 1.15
				var br := sqrt(maxf(1.0 - pow(bx / BODY.x, 2), 0.0))
				parts.append(_p("blanket%d" % i, "sphere", [0.75, BODY.y * br + 0.35, BODY.z * br + 0.35], [bx, 0.1, 0],
					["#3a9ac8", GOLD, "#d8484a", GOLD, "#3a9ac8"][i], {"accent": ["#1a5a8a", "#c8781a", "#8a2030", "#c8781a", "#1a5a8a"][i], "pattern": "bands", "cell": 0.7, "amount": 0.4}))
		"hooves":
			parts.append(_p("paw", "sphere", [2.1, 1.0, 1.25], [4.3, -4.0, 2.3], mix(body, "#ffffff", 0.4), {"mirror": true, "accent": body, "pattern": "speckle", "cell": 0.5}))
			parts.append(_p("hoof", "sphere", [0.8, 0.75, 1.0], [1.6, -0.1, 0], "#5a4030", {"parent": "paw", "accent": "#3a2618"}))
		"wool_top":
			var tufts := [[1.8, 4.6, 0.0], [0.9, 4.7, 1.7], [0.9, 4.7, -1.7], [-0.4, 5.3, 0.6], [2.6, 3.9, 1.3], [2.6, 3.9, -1.3]]
			for i in tufts.size():
				parts.append(_p("wool%d" % i, "sphere", [1.5, 1.35, 1.5], tufts[i], "#fffaf0", {"accent": "#d8ccb4", "pattern": "mottle", "cell": 0.6, "amount": 0.45}))
		"muzzle_llama":
			parts.append(_p("muzzle", "sphere", [1.9, 1.75, 1.9], [4.5, -1.5, 0], "#fffaf0", {"accent": "#e0d0b4", "pattern": "speckle", "cell": 0.5, "amount": 0.3}))
			parts.append(_p("nostril", "sphere", [0.2, 0.3, 0.2], [1.72, 0.55, 0.5], "#7a5a4a", {"parent": "muzzle", "mirror": true}))
			parts.append(_p("smile", "sphere", [0.2, 0.16, 0.7], [1.82, -0.35, 0], "#7a5a4a", {"parent": "muzzle"}))
		"lids":  # (half shut: it's nearly asleep)
			parts.append(_p("lid", "sphere", [0.9, 0.75, 1.25], _surf(2.2, 1.35, 1.0, -0.05), mix(body, SHADE, 0.2), {"mirror": true, "rot": [0, 0, -12], "hide": ["happy"], "accent": dark}))
		"zzz":
			for i in 2:
				var zr := 0.75 + i * 0.45
				parts.append(_p("zed%d" % i, "prism", [0.5], [0, 8.4 + i * 2.6, 6.6 + i * 1.1], "#6aa0f0", {"rot": [0, 90, 0], "accent": "#3a6ad0", "glow": true,
					"points": [[-zr, zr], [zr, zr], [zr, zr * 0.6], [-zr * 0.35, -zr * 0.6], [zr, -zr * 0.6], [zr, -zr], [-zr, -zr], [-zr, -zr * 0.6], [zr * 0.35, zr * 0.6], [-zr, zr * 0.6]]}))
		"peel_flaps":  # a half peeled banana's peel, hanging down in strips
			for ff: Array in [["flap_s", 78.0, true], ["flap_b", 150.0, true]]:
				var q := _dir(ff[1], 2.0, 0.35)
				var out := Vector3(q.x, 0, q.z).normalized()
				parts.append(_p(ff[0], "sphere", [1.9, 3.9, 0.55], q, "#ffd83a", {"mirror": ff[2], "rot": [-14, snappedf(rad_to_deg(atan2(out.x, out.z)), 0.1), 0],
					"accent": "#e0a01e", "pattern": "grain", "cell": 0.8, "amount": 0.4}))
				parts.append(_p(str(ff[0]) + "_tip", "sphere", [0.9, 1.3, 0.45], [0, -3.7, 0.55], "#e8b428", {"parent": ff[0], "rot": [-42, 0, 0], "accent": "#8a5a22"}))
		"peel_hood":
			parts.append(_p("hood", "sphere", [5.5, 2.9, 5.9], [-0.3, 3.4, 0], "#ffd83a", {"accent": "#e0a01e", "pattern": "grain", "cell": 0.9, "amount": 0.35}))
			parts.append(_p("neck", "limb", [2.0, 1.15, 3.4], [-0.1, 5.2, 0], "#ffd83a", {"rot": [180, 0, -12], "accent": "#e0a01e", "pattern": "grain", "cell": 0.7, "amount": 0.4}))
			parts.append(_p("neck_tip", "limb", [1.0, 0.75, 1.5], [0.6, 8.4, 0], "#6a4a22", {"rot": [180, 0, -30], "accent": "#3a2810", "pattern": "grain", "cell": 0.4}))
			for i in 5:
				var fr: Array = [[25.0, 38.0], [-35.0, 45.0], [70.0, 35.0], [-100.0, 40.0], [160.0, 42.0]][i]
				var fa := deg_to_rad(fr[0])
				var fe := deg_to_rad(fr[1])
				var fq := Vector3(5.5 * cos(fe) * cos(fa), 2.9 * sin(fe), 5.9 * cos(fe) * sin(fa))
				parts.append(_p("fleck%d" % i, "sphere", [0.5, 0.14, 0.35], fq, "#8a5a22", {"parent": "hood", "rot": _rot_to(Vector3(fq.x / 30.0, fq.y / 8.4, fq.z / 35.0)), "accent": "#5a3a12"}))
		"bow_side":
			parts.append(_p("bow", "sphere", [0.85, 0.85, 0.85], [3.7, 5.9, 2.4], "#ffc0dc", {"accent": "#ff6aa8"}))
			for i in 2:
				parts.append(_p("bow_loop%d" % i, "sphere", [0.6, 1.25, 1.65], [0, 0.1, -1.7 + i * 3.4], "#ff6aa8", {"parent": "bow", "rot": [25 - i * 50, 0, 0], "accent": "#c83a78", "pattern": "bands", "cell": 0.5, "amount": 0.35}))
		"crest", "crest_fire":
			var fire := tok == "crest_fire"
			var col := "#ffb43a" if fire else dark
			for cc: Array in [["crestA", [0.55, 2.6, 0.55], [1.0, 4.2, 0], 12], ["crestB", [0.55, 3.4, 0.55], [-0.3, 4.4, 0], 20], ["crestC", [0.5, 2.4, 0.5], [-1.5, 4.0, 0], 30]]:
				parts.append(_p(cc[0], "cone", cc[1], cc[2], col, {"rot": [0, 0, cc[3]], "accent": "#ff5a1a" if fire else mix(dark, INK, 0.3),
					"glow": fire and cc[0] == "crestB", "pattern": "bands", "cell": 0.5}))
		"fan":
			for ff: Array in [["fan1", 6.7, 2.75, true], ["fan2", 4.2, 5.82, true], ["fan_mid", 0.0, 7.0, false]]:
				var q := Vector3(-4.2, float(ff[2]) - BODY_Y, float(ff[1]))
				parts.append(_p(ff[0], "sphere", [0.45, 2.2, 1.8], q, "#2a8aa8", {"mirror": ff[3], "rot": _rot_to(Vector3(-0.3, q.y + 4.0, q.z)), "accent": "#1a5a7a", "pattern": "bands", "cell": 0.5}))
				parts.append(_p(str(ff[0]) + "_eye", "sphere", [0.55, 0.8, 0.8], [0, 1.0, 0], GOLD, {"parent": ff[0], "accent": "#2a6a3a", "pattern": "bands", "cell": 0.3, "amount": 0.5}))
		"spout":
			parts.append(_p("spout", "limb", [0.4, 0.3, 2.2], [0, 4.4, 0], "#bfe8ff", {"rot": [180, 0, 0], "glow": true}))
			parts.append(_p("drop", "sphere", [0.7, 0.7, 0.7], [0, 7.4, 1.3], "#bfe8ff", {"mirror": true, "accent": "#7ab8e0"}))
		"fin":
			parts.append(_p("fin", "cone", [2.0, 3.6, 0.6], [-0.8, 3.8, 0], body, {"rot": [0, 0, 22], "accent": dark, "pattern": "mottle", "cell": 0.8}))
		"teeth":
			parts.append(_p("jaw", "sphere", [0.5, 0.55, 1.6], _surf(0, -1.8, 1.0, -0.2), "#3a2a2a", {"accent": "#a83a4a"}))
			parts.append(_p("tooth1", "cone", [0.3, 0.7, 0.3], [4.85, -1.45, 0.9], BONE, {"rot": [180, 0, 0], "mirror": true}))
			parts.append(_p("tooth2", "cone", [0.3, 0.7, 0.3], [4.95, -1.45, 0], BONE, {"rot": [180, 0, 0]}))
		"gills":
			for gg: Array in [["gill0", 2.4, 0.8], ["gill1", 1.2, 0.1], ["gill2", 0.0, -0.6]]:
				parts.append(_p(gg[0], "limb", [0.5, 0.3, 1.8], [-0.6, gg[1], 4.4], "#ff7ab0", {"mirror": true, "rot": _rot_to(-Vector3(0, gg[2], 1.0)), "accent": "#c84a80", "pattern": "bands", "cell": 0.4}))
		"trunk":
			parts.append(_p("trunk", "limb", [1.3, 0.85, 3.6], [4.6, -0.6, 0], body, {"rot": [0, 0, 35], "accent": dark, "pattern": "bands", "cell": 0.5, "amount": 0.35}))
			parts.append(_p("trunk_tip", "limb", [0.85, 0.6, 1.6], [0, -3.5, 0], body, {"parent": "trunk", "rot": [0, 0, 55], "accent": dark, "pattern": "bands", "cell": 0.5, "amount": 0.35}))
		"tails":
			parts.append(_p("tail_a", "limb", [2.2, 1.0, 5.0], [-4.0, 0.6, 1.0], BONE, {"rot": [0, -45, -102], "mirror": true, "accent": "#c8bca8", "pattern": "grain", "cell": 0.6, "amount": 0.4}))
			parts.append(_p("tail_b", "limb", [2.2, 1.0, 5.0], [-4.2, 0.8, 0], BONE, {"rot": [0, 0, -112], "accent": "#c8bca8", "pattern": "grain", "cell": 0.6, "amount": 0.4}))
			for t: String in ["tail_a", "tail_b"]:
				parts.append(_p(t + "_tip", "sphere", [1.5, 1.8, 1.5], [0, -4.6, 0], "#ffd8c0", {"parent": t, "accent": "#e8a080"}))
		"facets":
			parts.append(_p("gem", "gem", [0.9, 3.0, 0.9], [0, 4.2, 0], "#d0e0ff", {"accent": "#7a9ae0", "pattern": "facets", "cell": 0.6, "amount": 0.5}))
			parts.append(_p("spark1", "prism", [0.3], [0.5, 5.0, -5.0], "#ffffff", {"points": _star4(1.2), "rot": [0, 90, 0], "glow": true}))
		"hem":
			parts.append(_p("skirt", "cone", [5.3, 3.0, 5.6], [0, -0.6, 0], body, {"rot": [180, 0, 0], "accent": mix(body, SHADE, 0.3), "pattern": "mottle", "cell": 2.0}))
			for hh: Array in [["hem0", 45.0, true], ["hem1", 135.0, true], ["hem2", 0.0, false], ["hem3", 180.0, false]]:
				var a := deg_to_rad(float(hh[1]))
				parts.append(_p(hh[0], "limb", [1.6, 0.5, 2.4], [3.6 * cos(a), -2.8, 3.8 * sin(a)], body, {"mirror": hh[2],
					"rot": _rot_to(-Vector3(0.3 * cos(a), -1.0, 0.3 * sin(a))), "accent": mix(body, SHADE, 0.3)}))
