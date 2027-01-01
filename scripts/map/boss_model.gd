class_name BossModel extends Node3D

## A boss or an enemy as a live 3D model on the world map (the regular enemies' models are in EnemyModels,
## by sprite sheet, so each world's skin has its own): the "3D" models (Settings "Player models", RigModel.wanted()),
## with the animated billboard as the fallback. Each boss is built from its ink sprite's own shapes and colours
## (tools/ink_bosses.py), in the player figures' style: smooth toon shading with a tight highlight (RigModel's
## gear shader) and ink lines - a thin one where parts overlap, a thicker one round the whole silhouette, as
## the ink sprites have. One model unit is one pixel of its sprite (MapEnemies.PIXEL world units), feet on
## y = 0, facing +x, +z its right.
##
## MODELS holds each boss as data:
##   parts: {name, parent ("root"), shape, size, at, rot (degrees), color, metal, glow, glass, mirror,
##           side (1 or -1: only on that side of a mirrored parent), only / hide (animations it shows in)}
##     shapes: sphere [rx, ry, rz] / box [x, y, z] / cyl [rx, h, rz] (centred) / cone [rx, h, rz] (up from
##             its base) / limb [r1, r2, length] (a tapered capsule hanging down -y from its joint) /
##             ring [radius, tube, radius] / prism (points in its x-y plane, size [depth]) / cape [w, length]
##     mirror: the part again on the other side (z negated); its children come along.
##     the look: "accent" (its second colour: patterns and the underside go toward it; by default a darker,
##     plum-shifted shade of its colour, as the ink style's shadows), "pattern" (grain, mottle, scales, bands,
##     speckle, facets), "cell" (the pattern's size, sprite pixels), "amount" (how much accent it shows).
##   anims: {name: [[part, channel, base, amp, cycles a second, phase, mirror phase, kind, side]...]}
##     channels: rx ry rz (degrees), px py pz (units), s sx sy sz (added to 1)
##     kinds: "s" a sine (default), "r" a ramp from base to base + amp over 1/freq s, "spin" turning freq a second
##     side: 1 or -1, only that side of a mirrored part (one arm throws)
##   Timing follows the sprite (play()'s `u`): in a looping sprite animation every sine fits a whole number of
##   cycles into the sprite's loop, so steps, flaps and bites land on its beats (only smoothly); a new
##   animation crossfades in from the last pose over BLEND.
##   stars: [head part, at, radius] - three stars circling the head while it's dazed.
##   eyes: [{name, parent, at, size, white, iris, glow, pupil}] - a pair of eyes (mirrored), each an eyeball, an
##     iris, a pupil and a glint; mark: [parent, at, size] - the ink style's little red curse mark;
##   like: another model to start from, with "recolor" {old: new}, "extra" parts, "drop" part names, its own
##     "anims" (added over the other's) and "scale".
## The billboard keeps playing underneath (MapEnemies): the model plays the same animation by name, blinks
## and flashes with it, and is posed every frame here (presentation only: nothing here touches the simulation).

const UNIT := 0.025  # MapEnemies.PIXEL
const INK_HEX := "#1f1420"
const INK := Color(INK_HEX)
const GOLD := "#c8a43a"
const BONE := "#e6dcc8"
const CURSE := "#d8261e"
const SHADOW_TONE := Color("#3a2244")  # the ink style's shadow plum
const PATTERNS := {"grain": 0, "mottle": 1, "scales": 2, "bands": 3, "speckle": 4, "facets": 5}
## The outline, as the sprites': near-black, about two sprite pixels thick round the silhouette (so it scales
## with the model, like a sprite's) and a thinner line where parts overlap; never thinner than a screen pixel
## or so, never heavier than a few. [width in sprite pixels, least px, most px, push in sprite pixels]
## The ink sheets' own plum-black (tools/inkstyle.py INK), the silhouette bolder than it was (2.6 px, 1.5..5 on screen),
## and a third heavier along the bottom (OUTER_BOTTOM: the sheets' bottom_ink), so the models read as boldly as the 2D art.
const OUTLINE := Color("#1f1420")
const INNER_INK := [1.0, 0.9, 2.2, 1.2]
const OUTER_INK := [3.1, 1.9, 5.6, 3.5]
const OUTER_BOTTOM := 0.4
## The outline hull (RigModel's HULL, with its width set in the world rather than on screen).
const HULL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front;
uniform vec4 color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float world_width = 0.04;
uniform float min_px = 1.0;
uniform float max_px = 4.0;
uniform float push = 0.05;
uniform float bottom = 0.0;  // (how much heavier the line is along the bottom of the silhouette: the outer line's)
varying vec3 v_pos;
uniform float far_fade = 0.0;   // (a model that turns into its billboard far off: it dissolves away over the
uniform float fade_band = 2.0;  //  last fade_band before far_fade, its sprite fading in as it goes; 0: never)
uniform float swap_k = 0.0;  // (this model's own way through its swap: BossModel.set_swap, on its own copy while it swaps)
float fade_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float fade_noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(fade_hash(i), fade_hash(i + vec3(1, 0, 0)), f.x), mix(fade_hash(i + vec3(0, 1, 0)), fade_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(fade_hash(i + vec3(0, 0, 1)), fade_hash(i + vec3(1, 0, 1)), f.x), mix(fade_hash(i + vec3(0, 1, 1)), fade_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
// how far through its dissolve this bit is: < 0 whole, > 0 gone (and just under 0, the glowing edge)
float fade_left(vec3 fp, vec3 node, vec3 cam) {
	if (far_fade <= 0.0) return -1.0;
	float k = clamp((swap_k - 0.4) / 0.6, 0.0, 1.0);  // (Styles.MODEL_FROM: the sprite's in first)
	if (k <= 0.0) return -1.0;
	return k * 1.12 - (fade_noise(fp * 0.32) * 0.7 + fade_noise(fp * 1.1) * 0.3);
}
void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_pos = VERTEX * s / 0.02;
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vp.z -= push;
	vec4 clip = PROJECTION_MATRIX * vp;
	float px = world_width * PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5 / max(clip.w, 0.001);
	px = clamp(px, min_px, max_px);
	vec2 d = normalize((PROJECTION_MATRIX * vec4(n, 0.0)).xy + vec2(1e-5));
	vec2 down = normalize((PROJECTION_MATRIX * vec4(0.0, -1.0, 0.0, 0.0)).xy + vec2(1e-5));
	px *= 1.0 + bottom * max(dot(d, down), 0.0);
	clip.xy += d * px / VIEWPORT_SIZE * 2.0 * clip.w;
	POSITION = clip;
}
void fragment() {
	if (fade_left(v_pos, NODE_POSITION_WORLD, CAMERA_POSITION_WORLD) > -0.06) discard;
	ALBEDO = color.rgb;
}
"""

const MODELS := {
	# ---------------------------------------------------------------- the Bog Sovereign (blob_king, 128x120)
	"boss_blob": {
		"stars": ["crown", [0, 14, 0], 22],
		"parts": [
			{"name": "body", "accent": "#3a4436", "pattern": "mottle", "cell": 22, "amount": 0.4, "shape": "sphere", "size": [52, 38, 46], "at": [0, 39, 0], "color": "#4e7832"},
			{"name": "skirt", "accent": "#2a3424", "pattern": "mottle", "cell": 9, "shape": "sphere", "size": [57, 7, 51], "at": [0, 5, 0], "color": "#3a5a28"},
			{"name": "drip", "accent": "#3a5a2a", "pattern": "mottle", "cell": 4, "parent": "body", "shape": "limb", "size": [5, 3, 16], "at": [-12, -16, 43], "color": "#4e7832", "mirror": true},
			{"name": "drip2", "accent": "#3a5a2a", "pattern": "mottle", "cell": 4, "parent": "body", "shape": "limb", "size": [4, 2.4, 11], "at": [22, -20, 38], "color": "#4e7832", "mirror": true},
			{"name": "bubble", "accent": "#eee6b8", "pattern": "mottle", "cell": 2, "parent": "body", "shape": "sphere", "size": [6, 6, 6], "at": [26, 6, 37], "color": "#a8b77c", "mirror": true},
			{"name": "bubble2", "accent": "#eee6b8", "pattern": "mottle", "cell": 2, "parent": "body", "shape": "sphere", "size": [4, 4, 4], "at": [6, -14, 43], "color": "#a8b77c", "mirror": true},
			{"name": "bubble3", "accent": "#eee6b8", "pattern": "mottle", "cell": 2, "parent": "body", "shape": "sphere", "size": [5, 5, 5], "at": [-28, 10, 38], "color": "#a8b77c"},
			{"name": "skull", "accent": "#a89870", "pattern": "mottle", "cell": 3, "parent": "body", "shape": "sphere", "size": [9, 8, 8], "at": [-38, 4, -22], "color": BONE},
			{"name": "skull_eye", "parent": "skull", "shape": "sphere", "size": [2.4, 2.6, 2], "at": [-2, 1, -6], "color": INK_HEX, "mirror": false},
			{"name": "bone", "accent": "#a89870", "pattern": "mottle", "cell": 3, "parent": "body", "shape": "limb", "size": [2.4, 2.4, 18], "at": [-44, 14, 6], "rot": [0, 0, 70], "color": BONE},
			{"name": "eye", "parent": "body", "shape": "sphere", "size": [9, 10, 7], "at": [42, 14, 17], "color": INK_HEX, "mirror": true},
			{"name": "iris", "parent": "eye", "shape": "sphere", "size": [5, 7, 5], "at": [4.6, 0, 0], "color": "#d8f04a", "glow": true},
			{"name": "pupil", "parent": "eye", "shape": "box", "size": [1.6, 7, 2], "at": [8.9, 0, 0], "color": INK_HEX},
			{"name": "brow", "parent": "body", "shape": "box", "size": [5, 3.5, 13], "at": [43, 27, 16], "rot": [-22, 0, 0], "color": INK_HEX, "mirror": true},
			{"name": "mouth", "accent": "#5a1a2a", "pattern": "mottle", "cell": 4, "parent": "body", "shape": "sphere", "size": [10, 9, 22], "at": [43, -7, 0], "color": "#2a1420"},
			{"name": "tooth", "accent": "#b8a47c", "pattern": "bands", "cell": 2.5, "amount": 0.4, "parent": "mouth", "shape": "cone", "size": [2.4, 6.5, 2.4], "at": [7, 6, 0], "rot": [180, 0, 0], "color": BONE},
			{"name": "tooth2", "accent": "#b8a47c", "pattern": "bands", "cell": 2.5, "amount": 0.4, "parent": "mouth", "shape": "cone", "size": [2.4, 6.5, 2.4], "at": [6.5, 6, 7], "rot": [180, 0, 0], "color": BONE, "mirror": true},
			{"name": "tooth3", "accent": "#b8a47c", "pattern": "bands", "cell": 2.5, "amount": 0.4, "parent": "mouth", "shape": "cone", "size": [2.2, 6, 2.2], "at": [5, 5.5, 14], "rot": [180, 0, 0], "color": BONE, "mirror": true},
			{"name": "fang", "accent": "#b8a47c", "pattern": "bands", "cell": 2.5, "amount": 0.4, "parent": "mouth", "shape": "cone", "size": [2.2, 6, 2.2], "at": [6.5, -6, 3.5], "color": BONE, "mirror": true},
			{"name": "fang2", "accent": "#b8a47c", "pattern": "bands", "cell": 2.5, "amount": 0.4, "parent": "mouth", "shape": "cone", "size": [2, 5, 2], "at": [5, -5.5, 11], "color": BONE, "mirror": true},
			{"name": "crown", "accent": "#7a5a18", "pattern": "bands", "cell": 3.2, "amount": 0.5, "shape": "cyl", "size": [16, 10, 16], "at": [0, 81, 0], "color": GOLD, "metal": true},
			{"name": "spike", "accent": "#8a6a20", "pattern": "mottle", "cell": 3, "parent": "crown", "shape": "cone", "size": [4, 12, 4], "at": [15, 4, 0], "rot": [0, 0, -15], "color": GOLD, "metal": true},
			{"name": "spike2", "accent": "#8a6a20", "pattern": "mottle", "cell": 3, "parent": "crown", "shape": "cone", "size": [4, 11, 4], "at": [4, 4, 15], "rot": [-15, 0, 0], "color": GOLD, "metal": true, "mirror": true},
			{"name": "spike3", "accent": "#8a6a20", "pattern": "mottle", "cell": 3, "parent": "crown", "shape": "cone", "size": [4, 10, 4], "at": [-12, 4, 9], "rot": [-12, 0, 10], "color": GOLD, "metal": true, "mirror": true},
			{"name": "gem", "parent": "crown", "shape": "sphere", "size": [3, 4, 3.4], "at": [16, 0, 0], "color": CURSE, "glow": true},
			{"name": "mark", "parent": "body", "shape": "box", "size": [12, 2.4, 2], "at": [6, 8, 45], "rot": [0, 0, 45], "color": CURSE, "glow": true},
			{"name": "mark2", "parent": "body", "shape": "box", "size": [12, 2.4, 2], "at": [6, 8, 45], "rot": [0, 0, -45], "color": CURSE, "glow": true},
			{"name": "shine", "parent": "body", "shape": "sphere", "size": [15, 6, 11], "at": [-6, 33, 16], "rot": [10, 0, 8], "color": "#86b456", "accent": "#b8d880", "pattern": "mottle", "cell": 4},
			{"name": "shine2", "parent": "body", "shape": "sphere", "size": [9, 4, 7], "at": [18, 31, -14], "rot": [-10, 0, -8], "color": "#86b456", "accent": "#b8d880", "pattern": "mottle", "cell": 3},
			{"name": "wart", "parent": "body", "shape": "sphere", "size": [3.6, 3.6, 3.6], "at": [-20, 20, 34], "color": "#4a6e2c", "accent": "#2e3a24", "mirror": true},
			{"name": "wart2", "parent": "body", "shape": "sphere", "size": [3, 3, 3], "at": [10, 30, 26], "color": "#4a6e2c", "accent": "#2e3a24", "mirror": true},
			{"name": "wart3", "parent": "body", "shape": "sphere", "size": [4, 4, 4], "at": [-34, -6, 33], "color": "#4a6e2c", "accent": "#2e3a24", "mirror": true},
			{"name": "wart4", "parent": "body", "shape": "sphere", "size": [2.6, 2.6, 2.6], "at": [-44, 14, 14], "color": "#4a6e2c", "accent": "#2e3a24"},
			{"name": "bubble4", "parent": "body", "shape": "sphere", "size": [3, 3, 3], "at": [-14, -20, 40], "color": "#c8c890", "accent": "#eee6b8", "mirror": true},
			{"name": "rib_bone", "parent": "body", "shape": "limb", "size": [1.6, 1.6, 12], "at": [-30, -14, 36], "rot": [0, 0, 60], "color": "#d8ccb4", "accent": "#a89870"},
			{"name": "glint", "parent": "eye", "shape": "sphere", "size": [1.4, 1.6, 1.4], "at": [8.4, 3, -2], "color": "#ffffff", "glow": true},
			{"name": "drool", "parent": "mouth", "shape": "limb", "size": [1.6, 0.8, 10], "at": [7, -5, -6], "color": "#86b456", "accent": "#5f8a3a"},
			{"name": "crown_rim", "parent": "crown", "shape": "ring", "size": [16.3, 1.3, 16.3], "at": [0, -5, 0], "color": "#e0c060", "accent": "#7a5a18", "metal": true},
			{"name": "crown_rim2", "parent": "crown", "shape": "ring", "size": [16.3, 1.0, 16.3], "at": [0, 5, 0], "color": "#e0c060", "accent": "#7a5a18", "metal": true},
			{"name": "jewel", "parent": "crown", "shape": "sphere", "size": [2.2, 2.4, 2.2], "at": [11.5, 0, 11.5], "color": "#3a9ad0", "accent": "#1a4a7a", "mirror": true},
			{"name": "jewel2", "parent": "crown", "shape": "sphere", "size": [2.2, 2.4, 2.2], "at": [-11.5, 0, 11.5], "color": "#3ac878", "accent": "#1a5a3a", "mirror": true},
		],
		"anims": {
			"idle": [["root", "sy", 0.0, 0.04, 1.0, 0.0], ["root", "sx", 0.0, -0.03, 1.0, 0.0], ["root", "sz", 0.0, -0.03, 1.0, 0.0],
				["crown", "py", 0.0, 1.6, 1.0, 0.0], ["drip", "sy", 0.1, 0.15, 0.8, 0.0, 0.5]],
			"jump": [["root", "sy", 0.12, 0.0, 1.0, 0.0], ["root", "sx", -0.08, 0.0, 1.0, 0.0], ["root", "sz", -0.08, 0.0, 1.0, 0.0],
				["crown", "py", 5.0, 0.0, 1.0, 0.0], ["drip", "sy", 0.5, 0.0, 1.0, 0.0]],
			"hurt": [["root", "rz", 0.0, 5.0, 7.0, 0.0], ["root", "sy", -0.06, 0.0, 1.0, 0.0]],
		},
	},
	# ---------------------------------------------------------------- El Toro (el_toro, 128x92)
	"boss_bull": {
		"stars": ["head", [0, 24, 0], 15],
		"parts": [
			{"name": "body", "accent": "#0e0806", "pattern": "mottle", "cell": 11, "amount": 0.6, "shape": "sphere", "size": [40, 21, 20], "at": [-6, 50, 0], "color": "#2a1a16"},
			{"name": "hump", "accent": "#0e0806", "pattern": "mottle", "cell": 11, "amount": 0.6, "shape": "sphere", "size": [24, 24, 21], "at": [16, 56, 0], "color": "#2a1a16"},
			{"name": "mane", "accent": "#4a2e26", "pattern": "mottle", "cell": 3, "parent": "hump", "shape": "cone", "size": [3.6, 13, 3.6], "at": [-12, 19, 5], "rot": [-15, 0, 30], "color": "#1a0e08", "mirror": true},
			{"name": "mane2", "accent": "#4a2e26", "pattern": "mottle", "cell": 3, "parent": "hump", "shape": "cone", "size": [3.6, 14, 3.6], "at": [-4, 21, 5], "rot": [-15, 0, 28], "color": "#1a0e08", "mirror": true},
			{"name": "mane3", "accent": "#4a2e26", "pattern": "mottle", "cell": 3, "parent": "hump", "shape": "cone", "size": [3.6, 13, 3.6], "at": [4, 21, 4], "rot": [-12, 0, 26], "color": "#1a0e08", "mirror": true},
			{"name": "mane4", "accent": "#4a2e26", "pattern": "mottle", "cell": 3, "parent": "hump", "shape": "cone", "size": [3.4, 11, 3.4], "at": [-8, 22, 0], "rot": [0, 0, 30], "color": "#1a0e08"},
			{"name": "scar", "parent": "hump", "shape": "box", "size": [1.6, 12, 2], "at": [-4, 2, 20], "rot": [0, 0, 20], "color": "#5a3a32", "mirror": true},
			{"name": "scar2", "parent": "body", "shape": "box", "size": [1.6, 12, 2], "at": [8, 4, 19], "rot": [0, 0, 20], "color": "#5a3a32"},
			{"name": "head", "accent": "#0e0806", "pattern": "mottle", "cell": 6, "amount": 0.5, "shape": "sphere", "size": [15, 13, 12], "at": [37, 53, 0], "color": "#2a1a16"},
			{"name": "muzzle", "accent": "#8a6a5c", "pattern": "mottle", "cell": 3.5, "amount": 0.45, "parent": "head", "shape": "sphere", "size": [10, 8, 9], "at": [12, -5, 0], "color": "#6a4a40"},
			{"name": "nostril", "parent": "muzzle", "shape": "sphere", "size": [2, 2, 2], "at": [9, 0, 4], "color": "#140a08", "mirror": true},
			{"name": "ring", "parent": "muzzle", "shape": "ring", "size": [4, 0.9, 4], "at": [9.5, -3, 0], "rot": [0, 0, 90], "color": GOLD, "metal": true},
			{"name": "eye", "parent": "head", "shape": "sphere", "size": [3, 3, 2.5], "at": [8, 4, 9.5], "color": CURSE, "glow": true, "mirror": true},
			{"name": "horn", "accent": "#9a8058", "pattern": "bands", "cell": 3.5, "amount": 0.45, "parent": "head", "shape": "cone", "size": [4.6, 19, 4.6], "at": [2, 8, 9], "rot": [70, 0, 0], "color": "#e6d8b8", "mirror": true},
			{"name": "horn_tip", "accent": "#9a8058", "pattern": "bands", "cell": 3.5, "amount": 0.45, "parent": "horn", "shape": "cone", "size": [3.2, 15, 3.2], "at": [0, 16, 0], "rot": [-60, 0, -20], "color": "#e6d8b8"},
			{"name": "fleg", "accent": "#1a0e08", "pattern": "mottle", "cell": 6, "amount": 0.65, "shape": "limb", "size": [6, 4.5, 30], "at": [24, 40, 10], "color": "#2a1a16", "mirror": true},
			{"name": "fhoof", "accent": "#3a2a20", "pattern": "bands", "cell": 2, "amount": 0.35, "parent": "fleg", "shape": "box", "size": [9, 5, 8], "at": [1, -31, 0], "color": "#1a0e08"},
			{"name": "bleg", "accent": "#1a0e08", "pattern": "mottle", "cell": 6, "amount": 0.65, "shape": "limb", "size": [7, 4.5, 30], "at": [-30, 40, 10], "color": "#2a1a16", "mirror": true},
			{"name": "bhoof", "accent": "#3a2a20", "pattern": "bands", "cell": 2, "amount": 0.35, "parent": "bleg", "shape": "box", "size": [9, 5, 8], "at": [1, -31, 0], "color": "#1a0e08"},
			{"name": "tail", "accent": "#1a0e08", "pattern": "mottle", "cell": 3, "shape": "limb", "size": [2.5, 1.6, 26], "at": [-44, 58, 0], "rot": [0, 0, -35], "color": "#2a1a16"},
			{"name": "tuft", "accent": "#4a2e26", "pattern": "mottle", "cell": 3, "parent": "tail", "shape": "sphere", "size": [4, 6, 4], "at": [0, -27, 0], "color": "#1a0e08"},
			{"name": "brand", "parent": "body", "shape": "box", "size": [12, 2.4, 2], "at": [-10, 4, 20], "rot": [0, 0, 45], "color": CURSE, "glow": true},
			{"name": "brand2", "parent": "body", "shape": "box", "size": [12, 2.4, 2], "at": [-10, 4, 20], "rot": [0, 0, -45], "color": CURSE, "glow": true},
			{"name": "brow", "parent": "head", "shape": "sphere", "size": [6, 3, 5], "at": [8, 8, 7], "rot": [-20, 0, 0], "color": "#24140f", "accent": "#120a06", "mirror": true},
			{"name": "horn_ring", "parent": "horn", "shape": "ring", "size": [4.4, 1.3, 4.4], "at": [0, 1.5, 0], "color": "#5a4a38", "accent": "#2a2018"},
			{"name": "horn_ring2", "parent": "horn", "shape": "ring", "size": [3.4, 1.0, 3.4], "at": [0, 6, 0], "color": "#5a4a38", "accent": "#2a2018"},
			{"name": "cheek_tuft", "parent": "head", "shape": "cone", "size": [3, 9, 3], "at": [-4, -6, 10], "rot": [60, 0, 30], "color": "#1a0e08", "accent": "#2a1a16", "mirror": true},
			{"name": "fknee", "parent": "fleg", "shape": "sphere", "size": [4.6, 4.6, 4.6], "at": [1, -15, 0], "color": "#2a1814", "accent": "#120a06"},
			{"name": "bknee", "parent": "bleg", "shape": "sphere", "size": [5.2, 5.2, 5.2], "at": [-1, -14, 0], "color": "#2a1814", "accent": "#120a06"},
			{"name": "ffetlock", "parent": "fleg", "shape": "cone", "size": [5.4, 6, 5.4], "at": [0, -24, 0], "rot": [180, 0, 0], "color": "#1a0e08", "accent": "#2a1a16", "pattern": "mottle", "cell": 2},
			{"name": "bfetlock", "parent": "bleg", "shape": "cone", "size": [5.4, 6, 5.4], "at": [0, -24, 0], "rot": [180, 0, 0], "color": "#1a0e08", "accent": "#2a1a16", "pattern": "mottle", "cell": 2},
			{"name": "ridge", "parent": "body", "shape": "cone", "size": [2.8, 8, 2.8], "at": [-16, 19, 0], "rot": [0, 0, 32], "color": "#1a0e08", "accent": "#2a1a16"},
			{"name": "ridge2", "parent": "body", "shape": "cone", "size": [2.4, 6, 2.4], "at": [-28, 16, 0], "rot": [0, 0, 36], "color": "#1a0e08", "accent": "#2a1a16"},
			{"name": "belly_shade", "parent": "body", "shape": "sphere", "size": [30, 9, 16], "at": [0, -13, 0], "color": "#2a1814", "accent": "#120a06", "pattern": "mottle", "cell": 6},
			{"name": "eye_glow", "parent": "eye", "shape": "sphere", "size": [1.4, 1.4, 1.4], "at": [1.6, 1, 1.4], "color": "#ffd0a0", "glow": true},
		],
		"anims": {
			"walk": [["fleg", "rz", 0.0, 22.0, 1.4, 0.0, 0.5], ["bleg", "rz", 0.0, 22.0, 1.4, 0.5, 0.5], ["root", "py", 0.0, 1.2, 2.8, 0.0],
				["head", "rz", 0.0, 3.0, 1.4, 0.0], ["tail", "rx", 0.0, 10.0, 1.4, 0.0]],
			"paw": [["fleg", "rz", -10.0, 28.0, 2.6, 0.0, 0.5], ["head", "rz", -18.0, 2.0, 2.6, 0.0], ["root", "rz", -4.0, 0.0, 1.0, 0.0],
				["tail", "rx", 0.0, 25.0, 3.0, 0.0]],
			"charge": [["head", "rz", -26.0, 3.0, 3.2, 0.0], ["root", "rz", -6.0, 0.0, 1.0, 0.0], ["fleg", "rz", 0.0, 38.0, 3.2, 0.0, 0.5],
				["bleg", "rz", 0.0, 38.0, 3.2, 0.5, 0.5], ["root", "py", 0.0, 2.5, 6.4, 0.0], ["tail", "rz", -45.0, 8.0, 3.2, 0.0]],
			"dazed": [["head", "ry", 0.0, 14.0, 1.1, 0.0], ["head", "rz", -10.0, 0.0, 1.0, 0.0], ["root", "rx", 0.0, 3.0, 1.1, 0.0],
				["fleg", "rx", -6.0, 0.0, 1.0, 0.0]],
			"hurt": [["root", "rz", 0.0, 4.0, 8.0, 0.0]],
		},
	},
	# ---------------------------------------------------------------- the Frost Golem (frost_golem, 120x128)
	"boss_golem": {
		"stars": ["head", [0, 24, 0], 16],
		"parts": [
			{"name": "leg", "accent": "#2a3e54", "pattern": "mottle", "cell": 6, "amount": 0.6, "shape": "limb", "size": [11, 10, 24], "at": [0, 30, 15], "color": "#344e6c", "mirror": true},
			{"name": "foot", "accent": "#6aa8d0", "pattern": "facets", "cell": 6, "amount": 0.55, "parent": "leg", "shape": "sphere", "size": [13, 6, 11], "at": [3, -26, 0], "color": "#a8d8f0"},
			{"name": "belly", "accent": "#6aa8d0", "pattern": "facets", "cell": 9, "amount": 0.6, "shape": "sphere", "size": [36, 32, 32], "at": [2, 52, 0], "color": "#a8d8f0"},
			{"name": "core", "parent": "belly", "shape": "sphere", "size": [9, 9, 7], "at": [32, 3, 0], "color": "#7fe0ff", "glow": true},
			{"name": "core_spark", "parent": "core", "shape": "sphere", "size": [3, 4, 3], "at": [6, 2, -2], "color": "#f4fcff", "glow": true},
			{"name": "crack", "parent": "belly", "shape": "box", "size": [1.6, 22, 2], "at": [26, 12, 16], "rot": [0, -30, 30], "color": "#5a7d92", "mirror": true},
			{"name": "crack2", "parent": "belly", "shape": "box", "size": [1.6, 14, 2], "at": [14, -14, 27], "rot": [0, -60, -25], "color": "#5a7d92"},
			{"name": "chest", "accent": "#2a3e54", "pattern": "speckle", "cell": 3, "amount": 0.7, "shape": "sphere", "size": [30, 20, 34], "at": [0, 82, 0], "color": "#344e6c"},
			{"name": "shoulder_spike", "accent": "#e8faff", "pattern": "facets", "cell": 3, "parent": "chest", "shape": "cone", "size": [5, 16, 5], "at": [-2, 13, 25], "rot": [40, 0, 10], "color": "#a8d8f0", "mirror": true},
			{"name": "shoulder_spike2", "accent": "#e8faff", "pattern": "facets", "cell": 3, "parent": "chest", "shape": "cone", "size": [4, 12, 4], "at": [9, 10, 29], "rot": [60, 0, -10], "color": "#a8d8f0", "mirror": true},
			{"name": "head", "accent": "#2a3e54", "pattern": "mottle", "cell": 6, "amount": 0.6, "shape": "sphere", "size": [15, 14, 14], "at": [8, 100, 0], "color": "#344e6c"},
			{"name": "face", "accent": "#1a2638", "pattern": "mottle", "cell": 3, "parent": "head", "shape": "box", "size": [6, 10, 20], "at": [12, -1, 0], "color": "#0e1420"},
			{"name": "eye", "parent": "head", "shape": "sphere", "size": [2.6, 2.2, 3], "at": [15.5, 1.6, 5.5], "color": "#7fe0ff", "glow": true, "mirror": true},
			{"name": "tooth", "parent": "head", "shape": "cone", "size": [1.6, 4, 1.6], "at": [15.5, -6.5, 0], "color": "#dff4ff"},
			{"name": "tooth2", "parent": "head", "shape": "cone", "size": [1.6, 4, 1.6], "at": [15.5, -6.5, 4], "color": "#dff4ff", "mirror": true},
			{"name": "tooth3", "parent": "head", "shape": "cone", "size": [1.5, 3.5, 1.5], "at": [15.3, -6.5, 8], "color": "#dff4ff", "mirror": true},
			{"name": "spike", "accent": "#e8faff", "pattern": "facets", "cell": 3, "parent": "head", "shape": "cone", "size": [4, 15, 4], "at": [0, 11, 0], "color": "#a8d8f0"},
			{"name": "spike2", "accent": "#e8faff", "pattern": "facets", "cell": 3, "parent": "head", "shape": "cone", "size": [3.6, 12, 3.6], "at": [-4, 9, 7], "rot": [30, 0, 10], "color": "#a8d8f0", "mirror": true},
			{"name": "spike3", "accent": "#e8faff", "pattern": "facets", "cell": 3, "parent": "head", "shape": "cone", "size": [3.2, 10, 3.2], "at": [6, 10, 5], "rot": [25, 0, -15], "color": "#a8d8f0", "mirror": true},
			{"name": "arm", "accent": "#2a3e54", "pattern": "mottle", "cell": 6, "amount": 0.6, "shape": "limb", "size": [10, 8, 26], "at": [0, 88, 36], "rot": [-8, 0, 0], "color": "#344e6c", "mirror": true},
			{"name": "fore", "accent": "#6aa8d0", "pattern": "facets", "cell": 6, "amount": 0.55, "parent": "arm", "shape": "limb", "size": [8, 11, 22], "at": [0, -26, 0], "color": "#a8d8f0"},
			{"name": "fist", "accent": "#6aa8d0", "pattern": "facets", "cell": 6, "amount": 0.55, "parent": "fore", "shape": "sphere", "size": [13, 13, 13], "at": [0, -26, 0], "color": "#a8d8f0"},
			{"name": "mark", "parent": "belly", "shape": "box", "size": [12, 2.4, 2], "at": [6, -8, 31], "rot": [0, 0, 45], "color": CURSE, "glow": true},
			{"name": "mark2", "parent": "belly", "shape": "box", "size": [12, 2.4, 2], "at": [6, -8, 31], "rot": [0, 0, -45], "color": CURSE, "glow": true},
			{"name": "bracer", "parent": "fore", "shape": "box", "size": [17, 8, 17], "at": [0, -7, 0], "color": "#344e6c", "accent": "#2a3e54", "pattern": "speckle", "cell": 2.5},
			{"name": "pauldron", "parent": "chest", "shape": "sphere", "size": [13, 9, 13], "at": [0, 8, 30], "color": "#3e5a7a", "accent": "#2a3e54", "pattern": "mottle", "cell": 5, "mirror": true},
			{"name": "glow_crack", "parent": "belly", "shape": "box", "size": [1.2, 18, 1.6], "at": [29, -10, -13], "rot": [0, 30, -30], "color": "#7fe0ff", "glow": true},
			{"name": "glow_crack2", "parent": "belly", "shape": "box", "size": [1.2, 12, 1.6], "at": [33, 12, -6], "rot": [0, 10, 40], "color": "#7fe0ff", "glow": true},
			{"name": "core_ring", "parent": "core", "shape": "ring", "size": [9.4, 1.6, 9.4], "at": [0, 0, 0], "rot": [0, 0, 90], "color": "#344e6c", "accent": "#2a3e54"},
			{"name": "back_shard", "parent": "chest", "shape": "cone", "size": [5, 18, 5], "at": [-24, 6, 10], "rot": [20, 0, 40], "color": "#a8d8f0", "accent": "#e8faff", "pattern": "facets", "cell": 3, "mirror": true},
			{"name": "back_shard2", "parent": "chest", "shape": "cone", "size": [6, 22, 6], "at": [-27, -2, 0], "rot": [0, 0, 55], "color": "#a8d8f0", "accent": "#e8faff", "pattern": "facets", "cell": 3},
			{"name": "knuckle", "parent": "fist", "shape": "cone", "size": [3, 8, 3], "at": [8, 6, 0], "rot": [0, 0, -50], "color": "#c8ecff", "accent": "#e8faff", "pattern": "facets", "cell": 2},
			{"name": "knuckle2", "parent": "fist", "shape": "cone", "size": [2.6, 7, 2.6], "at": [6, 7, 6], "rot": [20, 0, -40], "color": "#c8ecff", "accent": "#e8faff", "pattern": "facets", "cell": 2},
			{"name": "brow", "parent": "head", "shape": "box", "size": [6, 3, 20], "at": [13, 6, 0], "rot": [0, 0, -15], "color": "#3a5470", "accent": "#1a2638"},
			{"name": "frost", "parent": "head", "shape": "sphere", "size": [9, 4, 9], "at": [0, 10, 0], "color": "#c8ecff", "accent": "#e8faff", "pattern": "facets", "cell": 2},
			{"name": "rock_chunk", "parent": "belly", "shape": "box", "size": [12, 9, 10], "at": [-20, 18, 22], "rot": [20, 30, 10], "color": "#344e6c", "accent": "#2a3e54", "pattern": "speckle", "cell": 2.5, "mirror": true},
		],
		"anims": {
			"idle": [["root", "sy", 0.0, 0.015, 0.7, 0.0], ["arm", "rz", 0.0, 5.0, 0.7, 0.0], ["head", "rz", 0.0, 2.0, 0.7, 0.2],
				["core", "s", 0.0, 0.12, 1.4, 0.0]],
			"throw": [["arm", "rz", -50.0, 90.0, 1.8, 0.0, 0.5], ["root", "ry", 0.0, 8.0, 1.8, 0.0], ["core", "s", 0.0, 0.12, 1.4, 0.0]],
			"charge": [["root", "rz", -14.0, 0.0, 1.0, 0.0], ["leg", "rz", 0.0, 30.0, 2.4, 0.0, 0.5], ["arm", "rz", -35.0, 10.0, 2.4, 0.0, 0.5],
				["root", "py", 0.0, 2.0, 4.8, 0.0], ["core", "s", 0.2, 0.15, 3.0, 0.0]],
			"dazed": [["head", "ry", 0.0, 15.0, 1.0, 0.0], ["root", "rx", 0.0, 3.0, 1.0, 0.0], ["arm", "rz", 10.0, 0.0, 1.0, 0.0],
				["core", "s", -0.3, 0.0, 1.0, 0.0]],
		},
	},
	# ---------------------------------------------------------------- the Sky Dragon (sky_dragon, 704x320)
	"boss_dragon": {
		"parts": [
			{"name": "body", "accent": "#5a0e20", "pattern": "scales", "cell": 12, "amount": 0.7, "shape": "sphere", "size": [150, 62, 66], "at": [-10, 150, 0], "color": "#a8243a"},
			{"name": "belly", "accent": "#f4c88a", "pattern": "mottle", "cell": 12, "amount": 0.4, "shape": "sphere", "size": [126, 40, 56], "at": [-10, 122, 0], "color": "#e6a05a"},
			{"name": "ridge", "accent": "#8a4a20", "pattern": "mottle", "cell": 4, "parent": "belly", "shape": "box", "size": [3, 30, 60], "at": [-75, -6, 0], "color": "#c27a40"},
			{"name": "ridge2", "accent": "#8a4a20", "pattern": "mottle", "cell": 4, "parent": "belly", "shape": "box", "size": [3, 36, 76], "at": [-38, -4, 0], "color": "#c27a40"},
			{"name": "ridge3", "accent": "#8a4a20", "pattern": "mottle", "cell": 4, "parent": "belly", "shape": "box", "size": [3, 38, 80], "at": [0, -4, 0], "color": "#c27a40"},
			{"name": "ridge4", "accent": "#8a4a20", "pattern": "mottle", "cell": 4, "parent": "belly", "shape": "box", "size": [3, 36, 76], "at": [38, -4, 0], "color": "#c27a40"},
			{"name": "ridge5", "accent": "#8a4a20", "pattern": "mottle", "cell": 4, "parent": "belly", "shape": "box", "size": [3, 30, 60], "at": [75, -6, 0], "color": "#c27a40"},
			{"name": "spine", "accent": "#9a8a6a", "pattern": "bands", "cell": 6, "amount": 0.35, "parent": "body", "shape": "cone", "size": [7, 26, 7], "at": [-90, 54, 0], "rot": [0, 0, 22], "color": BONE},
			{"name": "spine2", "accent": "#9a8a6a", "pattern": "bands", "cell": 6, "amount": 0.35, "parent": "body", "shape": "cone", "size": [8, 32, 8], "at": [-60, 58, 0], "rot": [0, 0, 22], "color": BONE},
			{"name": "spine3", "accent": "#9a8a6a", "pattern": "bands", "cell": 6, "amount": 0.35, "parent": "body", "shape": "cone", "size": [8, 34, 8], "at": [-30, 60, 0], "rot": [0, 0, 22], "color": BONE},
			{"name": "spine4", "accent": "#9a8a6a", "pattern": "bands", "cell": 6, "amount": 0.35, "parent": "body", "shape": "cone", "size": [8, 34, 8], "at": [0, 60, 0], "rot": [0, 0, 22], "color": BONE},
			{"name": "spine5", "accent": "#9a8a6a", "pattern": "bands", "cell": 6, "amount": 0.35, "parent": "body", "shape": "cone", "size": [8, 30, 8], "at": [30, 58, 0], "rot": [0, 0, 22], "color": BONE},
			{"name": "spine6", "accent": "#9a8a6a", "pattern": "bands", "cell": 6, "amount": 0.35, "parent": "body", "shape": "cone", "size": [7, 24, 7], "at": [60, 52, 0], "rot": [0, 0, 22], "color": BONE},
			{"name": "neck", "accent": "#5a0e20", "pattern": "scales", "cell": 10, "amount": 0.7, "shape": "limb", "size": [40, 28, 125], "at": [110, 170, 0], "rot": [0, 0, 127], "color": "#a8243a"},
			{"name": "head", "accent": "#5a0e20", "pattern": "scales", "cell": 7, "amount": 0.7, "shape": "sphere", "size": [42, 28, 30], "at": [215, 246, 0], "color": "#a8243a"},
			{"name": "snout", "accent": "#5a0e20", "pattern": "scales", "cell": 5.5, "amount": 0.7, "parent": "head", "shape": "sphere", "size": [48, 16, 22], "at": [44, -4, 0], "color": "#a8243a"},
			{"name": "nostril", "parent": "snout", "shape": "sphere", "size": [3, 3, 3], "at": [44, 5, 8], "color": "#2a0a14", "mirror": true},
			{"name": "top_tooth", "parent": "snout", "shape": "cone", "size": [3, 9, 3], "at": [12, -13, 13], "rot": [180, 0, 0], "color": BONE, "mirror": true},
			{"name": "top_tooth2", "parent": "snout", "shape": "cone", "size": [3, 9, 3], "at": [26, -12, 12], "rot": [180, 0, 0], "color": BONE, "mirror": true},
			{"name": "top_tooth3", "parent": "snout", "shape": "cone", "size": [2.6, 8, 2.6], "at": [38, -10, 9], "rot": [180, 0, 0], "color": BONE, "mirror": true},
			{"name": "jaw", "accent": "#5a0e20", "pattern": "scales", "cell": 5.5, "amount": 0.7, "parent": "head", "shape": "sphere", "size": [40, 8, 18], "at": [18, -18, 0], "mesh_at": [22, 0, 0], "color": "#a8243a"},
			{"name": "jaw_tooth", "parent": "jaw", "shape": "cone", "size": [3, 8, 3], "at": [24, 5, 11], "color": BONE, "mirror": true},
			{"name": "jaw_tooth2", "parent": "jaw", "shape": "cone", "size": [3, 8, 3], "at": [40, 5, 9], "color": BONE, "mirror": true},
			{"name": "socket", "parent": "head", "shape": "sphere", "size": [10, 7, 6], "at": [20, 10, 24], "color": INK_HEX, "mirror": true},
			{"name": "eye", "parent": "socket", "shape": "sphere", "size": [6, 4.5, 3.4], "at": [3, 0, 3], "color": "#ffd23a", "glow": true},
			{"name": "pupil", "parent": "eye", "shape": "box", "size": [1.5, 7, 1.5], "at": [3, 0, 2.4], "color": INK_HEX},
			{"name": "horn", "accent": "#7a6a50", "pattern": "bands", "cell": 7, "amount": 0.4, "parent": "head", "shape": "cone", "size": [8, 72, 8], "at": [-10, 20, 16], "rot": [20, 0, 65], "color": BONE, "mirror": true},
			{"name": "horn2", "accent": "#7a6a50", "pattern": "bands", "cell": 7, "amount": 0.4, "parent": "head", "shape": "cone", "size": [5, 40, 5], "at": [-4, 22, 24], "rot": [45, 0, 70], "color": BONE, "mirror": true},
			{"name": "flame", "parent": "head", "shape": "sphere", "size": [22, 15, 15], "at": [104, -8, 0], "color": "#ff7a2a", "glow": true, "only": ["breath"]},
			{"name": "flame_core", "parent": "flame", "shape": "sphere", "size": [13, 8, 8], "at": [10, 0, 0], "color": "#fff1c8", "glow": true},
			{"name": "tail", "accent": "#5a0e20", "pattern": "scales", "cell": 12, "amount": 0.7, "shape": "limb", "size": [32, 20, 120], "at": [-150, 140, 0], "rot": [0, 0, -65], "color": "#a8243a"},
			{"name": "tail2", "accent": "#5a0e20", "pattern": "scales", "cell": 10, "amount": 0.7, "parent": "tail", "shape": "limb", "size": [20, 9, 115], "at": [0, -118, 0], "rot": [0, 0, 15], "color": "#a8243a"},
			{"name": "spade", "accent": "#7a0e18", "pattern": "mottle", "cell": 6, "parent": "tail2", "shape": "prism", "points": [[0, 4], [-16, -30], [0, -22], [16, -30]], "size": [5], "at": [0, -112, 0], "color": "#c4202e"},
			{"name": "fleg", "accent": "#5a0e20", "pattern": "scales", "cell": 7, "amount": 0.7, "shape": "limb", "size": [16, 12, 62], "at": [80, 108, 40], "rot": [0, 0, -15], "color": "#a8243a", "mirror": true},
			{"name": "fclaw", "parent": "fleg", "shape": "cone", "size": [2.6, 13, 2.6], "at": [6, -62, 0], "rot": [0, 0, -80], "color": BONE},
			{"name": "fclaw2", "parent": "fleg", "shape": "cone", "size": [2.6, 12, 2.6], "at": [6, -62, 6], "rot": [-10, 0, -80], "color": BONE},
			{"name": "fclaw3", "parent": "fleg", "shape": "cone", "size": [2.6, 12, 2.6], "at": [6, -62, -6], "rot": [10, 0, -80], "color": BONE},
			{"name": "bleg", "accent": "#5a0e20", "pattern": "scales", "cell": 7, "amount": 0.7, "shape": "limb", "size": [20, 13, 66], "at": [-92, 108, 44], "rot": [0, 0, 20], "color": "#a8243a", "mirror": true},
			{"name": "bclaw", "parent": "bleg", "shape": "cone", "size": [2.8, 14, 2.8], "at": [6, -66, 0], "rot": [0, 0, -80], "color": BONE},
			{"name": "bclaw2", "parent": "bleg", "shape": "cone", "size": [2.8, 13, 2.8], "at": [6, -66, 7], "rot": [-10, 0, -80], "color": BONE},
			{"name": "wing", "accent": "#5a0e20", "pattern": "scales", "cell": 5.5, "amount": 0.7, "shape": "limb", "size": [11, 6, 225], "at": [30, 196, 52], "rot": [-90, 0, 0], "color": "#a8243a", "mirror": true},
			{"name": "membrane", "accent": "#2e0814", "pattern": "mottle", "cell": 22, "amount": 0.6, "parent": "wing", "shape": "prism", "points": [[0, 0], [8, -225], [-60, -205], [-130, -170], [-190, -100], [-210, -30], [-120, 0]],
				"size": [3], "at": [0, 0, 0], "color": "#5a1a2e"},
			{"name": "finger", "parent": "wing", "shape": "box", "size": [3, 150, 4], "at": [-70, -120, 0], "rot": [0, 0, -38], "color": "#7a2a3e"},
			{"name": "finger2", "parent": "wing", "shape": "box", "size": [3, 130, 4], "at": [-110, -70, 0], "rot": [0, 0, -62], "color": "#7a2a3e"},
			{"name": "wing_claw", "parent": "wing", "shape": "cone", "size": [3, 14, 3], "at": [4, -225, 0], "rot": [0, 0, -100], "color": BONE},
			{"name": "mark", "parent": "body", "shape": "box", "size": [26, 5, 3], "at": [-20, 20, 64], "rot": [0, 0, 45], "color": CURSE, "glow": true},
			{"name": "mark2", "parent": "body", "shape": "box", "size": [26, 5, 3], "at": [-20, 20, 64], "rot": [0, 0, -45], "color": CURSE, "glow": true},
			{"name": "brow", "parent": "head", "shape": "sphere", "size": [16, 6, 8], "at": [16, 18, 20], "rot": [-15, 0, -10], "color": "#8a1a2e", "accent": "#4a0a18", "pattern": "scales", "cell": 4, "mirror": true},
			{"name": "cheek_spike", "parent": "head", "shape": "cone", "size": [4, 22, 4], "at": [-24, -4, 24], "rot": [60, 0, 90], "color": "#e6dcc8", "accent": "#9a8a6a", "pattern": "bands", "cell": 5, "mirror": true},
			{"name": "cheek_spike2", "parent": "head", "shape": "cone", "size": [3, 15, 3], "at": [-18, -14, 22], "rot": [70, 0, 110], "color": "#e6dcc8", "accent": "#9a8a6a", "mirror": true},
			{"name": "neck_spike", "parent": "neck", "shape": "cone", "size": [5, 18, 5], "at": [35, -25, 0], "rot": [0, 0, -95], "color": "#e6dcc8", "accent": "#9a8a6a"},
			{"name": "neck_spike2", "parent": "neck", "shape": "cone", "size": [5, 16, 5], "at": [32, -55, 0], "rot": [0, 0, -95], "color": "#e6dcc8", "accent": "#9a8a6a"},
			{"name": "neck_spike3", "parent": "neck", "shape": "cone", "size": [4, 14, 4], "at": [29, -85, 0], "rot": [0, 0, -95], "color": "#e6dcc8", "accent": "#9a8a6a"},
			{"name": "neck_belly", "parent": "neck", "shape": "limb", "size": [26, 18, 110], "at": [-14, -6, 0], "color": "#e6a05a", "accent": "#c27a40", "pattern": "bands", "cell": 9, "amount": 0.6},
			{"name": "tail_spike", "parent": "tail", "shape": "cone", "size": [5, 16, 5], "at": [-27, -40, 0], "rot": [0, 0, 95], "color": "#e6dcc8", "accent": "#9a8a6a"},
			{"name": "tail_spike2", "parent": "tail", "shape": "cone", "size": [4.4, 14, 4.4], "at": [-23, -82, 0], "rot": [0, 0, 95], "color": "#e6dcc8", "accent": "#9a8a6a"},
			{"name": "tail_spike3", "parent": "tail2", "shape": "cone", "size": [3.6, 11, 3.6], "at": [-15, -40, 0], "rot": [0, 0, 95], "color": "#e6dcc8", "accent": "#9a8a6a"},
			{"name": "eye_glint", "parent": "eye", "shape": "sphere", "size": [1.6, 1.6, 1.4], "at": [3, 2, 1], "color": "#ffffff", "glow": true},
			{"name": "lip", "parent": "snout", "shape": "sphere", "size": [44, 5, 21], "at": [4, -11, 0], "color": "#7a1428", "accent": "#3a0a14", "pattern": "scales", "cell": 4},
			{"name": "knee_spur", "parent": "bleg", "shape": "cone", "size": [4, 14, 4], "at": [-14, -10, 0], "rot": [0, 0, 110], "color": "#e6dcc8", "accent": "#9a8a6a"},
		],
		"anims": {
			"fly": [["wing", "rx", -10.0, 38.0, 0.9, 0.0], ["root", "py", 0.0, 8.0, 0.9, 0.25], ["tail", "ry", 0.0, 8.0, 0.6, 0.0],
				["tail2", "ry", 0.0, 12.0, 0.6, 0.2], ["head", "rz", 0.0, 4.0, 0.9, 0.0], ["neck", "rz", 0.0, 3.0, 0.9, 0.0]],
			"breath": [["wing", "rx", -10.0, 15.0, 0.9, 0.0], ["head", "rz", 12.0, 0.0, 1.0, 0.0], ["jaw", "rz", -28.0, 3.0, 6.0, 0.0],
				["flame", "s", 0.0, 0.2, 6.0, 0.0], ["root", "py", 0.0, 4.0, 0.9, 0.25]],
			"hurt": [["root", "rz", 0.0, 3.0, 8.0, 0.0], ["wing", "rx", 20.0, 6.0, 4.0, 0.0], ["jaw", "rz", -15.0, 0.0, 1.0, 0.0]],
		},
	},
	# ---------------------------------------------------------------- the Phantom King (phantom_king, 128x128)
	"boss_phantom": {
		"stars": ["head", [0, 28, 0], 15],
		"parts": [
			{"name": "robe", "accent": "#120a1c", "pattern": "mottle", "cell": 13, "amount": 0.6, "shape": "cone", "size": [40, 94, 34], "at": [0, 6, 0], "color": "#2a1a3c"},
			{"name": "hem", "accent": "#120a1c", "pattern": "mottle", "cell": 13, "amount": 0.6, "parent": "robe", "shape": "cone", "size": [7, 15, 7], "at": [37, 4, 0], "rot": [180, 0, 0], "color": "#2a1a3c"},
			{"name": "hem2", "accent": "#120a1c", "pattern": "mottle", "cell": 13, "amount": 0.6, "parent": "robe", "shape": "cone", "size": [7, 17, 7], "at": [26, 4, 23], "rot": [180, 0, 0], "color": "#2a1a3c", "mirror": true},
			{"name": "hem3", "accent": "#120a1c", "pattern": "mottle", "cell": 13, "amount": 0.6, "parent": "robe", "shape": "cone", "size": [7, 14, 7], "at": [0, 4, 33], "rot": [180, 0, 0], "color": "#2a1a3c", "mirror": true},
			{"name": "hem4", "accent": "#120a1c", "pattern": "mottle", "cell": 13, "amount": 0.6, "parent": "robe", "shape": "cone", "size": [7, 18, 7], "at": [-27, 4, 23], "rot": [180, 0, 0], "color": "#2a1a3c", "mirror": true},
			{"name": "hem5", "accent": "#120a1c", "pattern": "mottle", "cell": 13, "amount": 0.6, "parent": "robe", "shape": "cone", "size": [7, 15, 7], "at": [-38, 4, 0], "rot": [180, 0, 0], "color": "#2a1a3c"},
			{"name": "fold", "parent": "robe", "shape": "box", "size": [2, 54, 2], "at": [24, 32, 13], "rot": [0, 0, 22], "color": "#241634", "mirror": true},
			{"name": "fold2", "parent": "robe", "shape": "box", "size": [2, 50, 2], "at": [6, 32, 26], "rot": [-22, 0, 0], "color": "#241634", "mirror": true},
			{"name": "shoulders", "accent": "#120a1c", "pattern": "mottle", "cell": 13, "amount": 0.6, "shape": "sphere", "size": [24, 14, 30], "at": [0, 80, 0], "color": "#2a1a3c"},
			{"name": "head", "accent": "#1c1028", "pattern": "mottle", "cell": 7, "amount": 0.55, "shape": "sphere", "size": [20, 22, 19], "at": [2, 99, 0], "color": "#2a1a3c"},
			{"name": "void", "parent": "head", "shape": "sphere", "size": [10, 14, 12], "at": [13, -2, 0], "color": "#0a0610"},
			{"name": "eye", "parent": "head", "shape": "sphere", "size": [2.4, 2.2, 2.2], "at": [22, 1, 4.5], "color": "#ff5a4a", "glow": true, "mirror": true},
			{"name": "tooth", "parent": "head", "shape": "cone", "size": [1.1, 3, 1.1], "at": [22, -7, 0], "color": "#e8e0f0"},
			{"name": "tooth2", "parent": "head", "shape": "cone", "size": [1.1, 3, 1.1], "at": [21.6, -7, 2.6], "color": "#e8e0f0", "mirror": true},
			{"name": "antler", "accent": "#a89880", "pattern": "bands", "cell": 3.5, "amount": 0.4, "parent": "head", "shape": "limb", "size": [2.6, 1.5, 22], "at": [-2, 18, 8], "rot": [-143, 0, 20], "color": BONE, "mirror": true},
			{"name": "tine", "accent": "#a89880", "pattern": "bands", "cell": 3.5, "amount": 0.4, "parent": "antler", "shape": "limb", "size": [1.8, 1.0, 10], "at": [0, -12, 0], "rot": [0, 0, 140], "color": BONE},
			{"name": "tine2", "accent": "#a89880", "pattern": "bands", "cell": 3.5, "amount": 0.4, "parent": "antler", "shape": "limb", "size": [1.6, 0.9, 8], "at": [0, -18, 0], "rot": [30, 0, -140], "color": BONE},
			{"name": "gem", "parent": "head", "shape": "sphere", "size": [4, 5, 3], "at": [8, 21, 0], "color": CURSE, "glow": true},
			{"name": "arm", "accent": "#1c1028", "pattern": "mottle", "cell": 7, "amount": 0.55, "shape": "limb", "size": [9, 12, 34], "at": [4, 82, 28], "rot": [0, 0, 25], "color": "#2a1a3c", "mirror": true},
			{"name": "claw", "accent": "#7a7090", "pattern": "bands", "cell": 2.5, "parent": "arm", "shape": "cone", "size": [1.6, 11, 1.6], "at": [0, -34, 0], "rot": [180, 0, 15], "color": "#c8c0d8"},
			{"name": "claw2", "accent": "#7a7090", "pattern": "bands", "cell": 2.5, "parent": "arm", "shape": "cone", "size": [1.6, 10, 1.6], "at": [0, -34, 4], "rot": [195, 0, 15], "color": "#c8c0d8"},
			{"name": "claw3", "accent": "#7a7090", "pattern": "bands", "cell": 2.5, "parent": "arm", "shape": "cone", "size": [1.6, 10, 1.6], "at": [0, -34, -4], "rot": [165, 0, 15], "color": "#c8c0d8"},
			{"name": "hand_glow", "parent": "arm", "shape": "sphere", "size": [7, 7, 7], "at": [0, -46, 0], "color": "#c86aff", "glow": true, "only": ["cast"]},
			{"name": "hand_glow_core", "parent": "hand_glow", "shape": "sphere", "size": [3, 3, 3], "at": [2, 0, 0], "color": "#f0d8ff", "glow": true},
			{"name": "mark", "parent": "robe", "shape": "box", "size": [11, 2.2, 2], "at": [8, 28, 27], "rot": [0, 0, 45], "color": CURSE, "glow": true},
			{"name": "mark2", "parent": "robe", "shape": "box", "size": [11, 2.2, 2], "at": [8, 28, 27], "rot": [0, 0, -45], "color": CURSE, "glow": true},
			{"name": "hood_rim", "parent": "head", "shape": "ring", "size": [12.5, 2.2, 12.5], "at": [11, -2, 0], "rot": [0, 0, 90], "color": "#5a3a78", "accent": "#2a1840", "pattern": "mottle", "cell": 4},
			{"name": "hem_trim", "parent": "robe", "shape": "ring", "size": [38, 2.4, 32], "at": [0, 6, 0], "color": "#5a3a78", "accent": "#2a1840", "pattern": "mottle", "cell": 5},
			{"name": "trim_gold", "parent": "robe", "shape": "ring", "size": [36.5, 1.0, 30.7], "at": [0, 9.5, 0], "color": "#c8a43a", "accent": "#7a5a18", "metal": true},
			{"name": "clasp", "parent": "shoulders", "shape": "ring", "size": [5, 1.6, 5], "at": [22, -2, 0], "rot": [0, 0, 90], "color": "#c8a43a", "accent": "#7a5a18", "metal": true},
			{"name": "clasp_gem", "parent": "shoulders", "shape": "sphere", "size": [3, 3.4, 3], "at": [23, -2, 0], "color": "#c86aff", "glow": true},
			{"name": "sleeve_rag", "parent": "arm", "shape": "cone", "size": [5, 13, 5], "at": [-5, -30, 0], "rot": [180, 0, -20], "color": "#2a1840", "accent": "#120a1c"},
			{"name": "sleeve_rag2", "parent": "arm", "shape": "cone", "size": [4, 10, 4], "at": [2, -31, 5], "rot": [200, 0, -10], "color": "#2a1840", "accent": "#120a1c"},
			{"name": "crown_spike", "parent": "head", "shape": "cone", "size": [2, 8, 2], "at": [4, 19, 6], "rot": [-20, 0, -10], "color": "#e6dcc8", "accent": "#a89880", "mirror": true},
			{"name": "wisp", "parent": "robe", "shape": "sphere", "size": [3.6, 5, 3.6], "at": [22, -1, 22], "color": "#7a4aa8", "glow": true, "mirror": true},
			{"name": "wisp2", "parent": "robe", "shape": "sphere", "size": [3, 4, 3], "at": [-26, -1, 16], "color": "#7a4aa8", "glow": true, "mirror": true},
			{"name": "chain", "parent": "shoulders", "shape": "ring", "size": [26, 0.9, 30], "at": [2, -6, 0], "rot": [0, 0, -18], "color": "#8a8098", "accent": "#3a3448", "metal": true},
		],
		"anims": {
			"idle": [["root", "py", 0.0, 4.0, 0.5, 0.0], ["arm", "rz", 0.0, 6.0, 0.5, 0.0], ["robe", "ry", 0.0, 3.0, 0.4, 0.0],
				["hem", "rz", 0.0, 8.0, 0.8, 0.0], ["hem3", "rx", 0.0, 8.0, 0.8, 0.3, 0.5]],
			"cast": [["arm", "rz", 90.0, 8.0, 3.0, 0.0], ["arm", "rx", -20.0, 0.0, 1.0, 0.0], ["root", "py", 0.0, 3.0, 0.5, 0.0],
				["hand_glow", "s", 0.0, 0.25, 5.0, 0.0], ["head", "rz", 8.0, 0.0, 1.0, 0.0]],
			"swoop": [["root", "rz", -30.0, 0.0, 1.0, 0.0], ["arm", "rz", -65.0, 6.0, 4.0, 0.0], ["hem", "rz", 25.0, 10.0, 4.0, 0.0]],
			"dazed": [["head", "ry", 0.0, 18.0, 1.0, 0.0], ["root", "rz", 8.0, 0.0, 1.0, 0.0], ["root", "py", -4.0, 0.0, 1.0, 0.0],
				["arm", "rz", -25.0, 0.0, 1.0, 0.0]],
			"hurt": [["root", "rz", 0.0, 4.0, 8.0, 0.0]],
		},
	},
	# ---------------------------------------------------------------- Captain Cannonbeard (captain, 80x116)
	"boss_captain": {
		"stars": ["head", [0, 28, 0], 12],
		"parts": [
			{"name": "leg", "accent": "#151018", "pattern": "mottle", "cell": 5, "shape": "limb", "size": [6, 5, 32], "at": [0, 40, 8], "color": "#2a2430", "mirror": true},
			{"name": "boot", "accent": "#3a2a24", "pattern": "mottle", "cell": 3, "parent": "leg", "shape": "box", "size": [14, 9, 9], "at": [3, -34, 0], "color": "#140e10"},
			{"name": "cuff", "accent": "#3a2a24", "pattern": "mottle", "cell": 3, "parent": "leg", "shape": "box", "size": [10, 4, 11], "at": [0, -25, 0], "color": "#140e10"},
			{"name": "skirt", "accent": "#3a0a14", "pattern": "mottle", "cell": 8, "amount": 0.5, "shape": "cone", "size": [20, 52, 21], "at": [0, 22, 0], "color": "#6a1e2a"},
			{"name": "torso", "accent": "#3a0a14", "pattern": "mottle", "cell": 8, "amount": 0.5, "shape": "sphere", "size": [15, 26, 17], "at": [0, 64, 0], "color": "#6a1e2a"},
			{"name": "vest", "accent": "#14101a", "pattern": "bands", "cell": 3, "shape": "box", "size": [3, 24, 9], "at": [14.4, 63, 0], "color": "#2a2430"},
			{"name": "button", "shape": "sphere", "size": [2, 2, 2], "at": [16, 56, 6], "color": GOLD, "metal": true, "mirror": true},
			{"name": "button2", "shape": "sphere", "size": [2, 2, 2], "at": [16, 64, 6], "color": GOLD, "metal": true, "mirror": true},
			{"name": "button3", "shape": "sphere", "size": [2, 2, 2], "at": [15.4, 72, 6], "color": GOLD, "metal": true, "mirror": true},
			{"name": "belt", "shape": "cyl", "size": [17, 4, 18], "at": [0, 46, 0], "color": "#140e10"},
			{"name": "buckle", "shape": "box", "size": [2, 5, 6], "at": [17.5, 46, 0], "color": GOLD, "metal": true},
			{"name": "epaulette", "shape": "sphere", "size": [7, 3.5, 7], "at": [0, 86, 16], "color": GOLD, "metal": true, "mirror": true},
			{"name": "fringe", "parent": "epaulette", "shape": "cone", "size": [1.4, 6, 1.4], "at": [4, -2, 5], "rot": [180, 0, 0], "color": GOLD, "metal": true},
			{"name": "fringe2", "parent": "epaulette", "shape": "cone", "size": [1.4, 6, 1.4], "at": [-4, -2, 5], "rot": [180, 0, 0], "color": GOLD, "metal": true},
			{"name": "arm", "accent": "#3a0a14", "pattern": "mottle", "cell": 8, "amount": 0.5, "shape": "limb", "size": [5.5, 5, 28], "at": [0, 84, 18], "color": "#6a1e2a", "mirror": true},
			{"name": "hand", "parent": "arm", "shape": "sphere", "size": [4, 4, 4], "at": [0, -30, 0], "color": "#b4c4a8", "side": 1},
			{"name": "gun", "accent": "#2a2a34", "pattern": "bands", "cell": 4, "amount": 0.3, "parent": "arm", "shape": "box", "size": [24, 3.6, 3.6], "at": [0, -31, 0], "mesh_at": [10, 0, 0], "color": "#5a5868", "metal": true, "side": 1},
			{"name": "stock", "accent": "#2a1a10", "pattern": "bands", "cell": 1.5, "amount": 0.5, "parent": "gun", "shape": "box", "size": [9, 7, 4], "at": [-2, -3, 0], "rot": [0, 0, -20], "color": "#4a3226"},
			{"name": "flash", "parent": "gun", "shape": "sphere", "size": [8, 7, 7], "at": [25, 0, 0], "color": "#ffb43a", "glow": true, "only": ["fire"]},
			{"name": "flash_core", "parent": "flash", "shape": "sphere", "size": [4, 3, 3], "at": [2, 0, 0], "color": "#fff1c8", "glow": true},
			{"name": "hook", "parent": "arm", "shape": "cone", "size": [2, 10, 2], "at": [0, -29, 0], "rot": [180, 0, 0], "color": "#c8ccd8", "metal": true, "side": -1},
			{"name": "hook_tip", "parent": "hook", "shape": "cone", "size": [1.4, 6, 1.4], "at": [0, 9, 0], "rot": [0, 0, -120], "color": "#c8ccd8", "metal": true},
			{"name": "head", "accent": "#6a7a5a", "pattern": "mottle", "cell": 3.5, "amount": 0.55, "shape": "sphere", "size": [11, 12, 11], "at": [2, 96, 0], "color": "#b4c4a8"},
			{"name": "eye", "parent": "head", "shape": "sphere", "size": [2.2, 2, 2], "at": [10, 2, 4], "color": "#ffd23a", "glow": true},
			{"name": "patch", "parent": "head", "shape": "box", "size": [2, 5, 5], "at": [10.3, 2, -4], "color": "#140e10"},
			{"name": "strap", "parent": "head", "shape": "ring", "size": [11.2, 0.8, 11.2], "at": [0, 4, 0], "rot": [0, 0, -15], "color": "#140e10"},
			{"name": "scar", "parent": "head", "shape": "box", "size": [1.4, 8, 2], "at": [6, 8, 8], "rot": [30, 0, 30], "color": "#5a6a58"},
			{"name": "tooth", "parent": "head", "shape": "cone", "size": [1.1, 2.6, 1.1], "at": [10.4, -5, 1.5], "rot": [180, 0, 0], "color": "#d8c890", "mirror": true},
			{"name": "beard", "accent": "#1a1620", "pattern": "bands", "cell": 2.6, "amount": 0.55, "parent": "head", "shape": "limb", "size": [6, 2, 20], "at": [6, -8, 0], "rot": [0, 0, 14], "color": "#3a3440"},
			{"name": "beard_tie", "parent": "beard", "shape": "ring", "size": [3.2, 0.9, 3.2], "at": [0, -12, 0], "color": GOLD, "metal": true},
			{"name": "hat", "accent": "#0a080e", "pattern": "mottle", "cell": 5, "parent": "head", "shape": "cyl", "size": [10.5, 11, 10.5], "at": [0, 14, 0], "color": "#1f1a24", "hide": ["hatless"]},
			{"name": "brim", "accent": "#0a080e", "pattern": "mottle", "cell": 5, "parent": "hat", "shape": "sphere", "size": [30, 11, 9], "at": [0, 3, 0], "color": "#1f1a24"},
			{"name": "trim", "parent": "hat", "shape": "sphere", "size": [30.6, 2.4, 9.6], "at": [0, -2, 0], "color": GOLD, "metal": true},
			{"name": "emblem", "parent": "hat", "shape": "sphere", "size": [3, 3, 2], "at": [0, 6, 8], "color": BONE, "mirror": true},
			{"name": "mark", "parent": "torso", "shape": "box", "size": [10, 2, 2], "at": [6, -4, 16], "rot": [0, 0, 45], "color": CURSE, "glow": true},
			{"name": "mark2", "parent": "torso", "shape": "box", "size": [10, 2, 2], "at": [6, -4, 16], "rot": [0, 0, -45], "color": CURSE, "glow": true},
			{"name": "lapel", "shape": "box", "size": [3, 20, 5], "at": [13.6, 70, 6.5], "rot": [18, 0, 0], "color": "#8a2a36", "accent": "#4a1018", "mirror": true},
			{"name": "lapel_trim", "shape": "box", "size": [1.2, 20, 1.4], "at": [15.2, 70, 8.6], "rot": [18, 0, 0], "color": "#c8a43a", "accent": "#7a5a18", "metal": true, "mirror": true},
			{"name": "jabot", "shape": "sphere", "size": [4, 6, 5], "at": [15.5, 79, 0], "color": "#e8e0cc", "accent": "#a89c84", "pattern": "mottle", "cell": 2},
			{"name": "sleeve_cuff", "parent": "arm", "shape": "ring", "size": [5.4, 1.8, 5.4], "at": [0, -24, 0], "color": "#c8a43a", "accent": "#7a5a18", "metal": true},
			{"name": "bandolier", "parent": "torso", "shape": "ring", "size": [15.6, 1.5, 17.4], "at": [0, 2, 0], "rot": [0, 0, -35], "color": "#3a2a24", "accent": "#1a1008", "pattern": "bands", "cell": 2},
			{"name": "bones", "parent": "hat", "shape": "box", "size": [7, 1.2, 1.2], "at": [0, 6, 8.4], "rot": [0, 0, 45], "color": "#e6dcc8", "mirror": true},
			{"name": "bones2", "parent": "hat", "shape": "box", "size": [7, 1.2, 1.2], "at": [0, 6, 8.4], "rot": [0, 0, -45], "color": "#e6dcc8", "mirror": true},
			{"name": "earring", "parent": "head", "shape": "ring", "size": [1.8, 0.5, 1.8], "at": [0, -4, 11], "rot": [90, 0, 0], "color": "#c8a43a", "metal": true},
			{"name": "beard_tie2", "parent": "beard", "shape": "ring", "size": [2.4, 0.8, 2.4], "at": [0, -17, 0], "color": "#c8a43a", "metal": true},
			{"name": "brow", "parent": "head", "shape": "box", "size": [2, 1.6, 5], "at": [10, 5.5, 4], "rot": [-15, 0, 0], "color": "#2a2430"},
			{"name": "coat_tail", "shape": "cape", "size": [26, 34], "at": [-12, 50, 0], "color": "#5a1822", "accent": "#3a0a14", "pattern": "mottle", "cell": 6},
			{"name": "pistol_brass", "parent": "gun", "shape": "ring", "size": [2.2, 0.7, 2.2], "at": [18, 0, 0], "rot": [0, 0, 90], "color": "#c8a43a", "metal": true, "side": 1},
		],
		"anims": {
			"walk": [["leg", "rz", 0.0, 25.0, 1.5, 0.0, 0.5], ["arm", "rz", 0.0, -15.0, 1.5, 0.0, 0.5], ["root", "py", 0.0, 1.2, 3.0, 0.0],
				["beard", "rz", 0.0, 6.0, 1.5, 0.0]],
			"fire": [["arm", "rz", 85.0, 6.0, 2.2, 0.0, 0.5], ["root", "rz", 0.0, 2.0, 2.2, 0.0], ["flash", "s", 0.0, 0.3, 8.0, 0.0]],
			"hatless": [["leg", "rz", 0.0, 32.0, 2.2, 0.0, 0.5], ["arm", "rz", 150.0, 20.0, 3.0, 0.0, 0.5], ["root", "py", 0.0, 2.0, 4.4, 0.0],
				["head", "ry", 0.0, 10.0, 2.2, 0.0]],
			"jump": [["leg", "rz", 25.0, 0.0, 1.0, 0.0], ["arm", "rz", 70.0, 0.0, 1.0, 0.0], ["beard", "rz", 26.0, 0.0, 1.0, 0.0]],
			"hurt": [["root", "rz", 0.0, 4.0, 8.0, 0.0]],
		},
	},
	# ---------------------------------------------------------------- the Pharaoh (pharaoh, 88x124)
	"boss_pharaoh": {
		"stars": ["head", [0, 26, 0], 13],
		"parts": [
			{"name": "wrap", "accent": "#9a8a68", "pattern": "bands", "cell": 4.5, "amount": 0.55, "shape": "limb", "size": [3.6, 2.4, 42], "at": [3, 48, 6], "color": "#d8c8a0", "mirror": true},
			{"name": "wrap2", "accent": "#9a8a68", "pattern": "bands", "cell": 4.5, "amount": 0.55, "shape": "limb", "size": [3.2, 2.2, 36], "at": [-4, 48, 12], "color": "#d8c8a0", "mirror": true},
			{"name": "hips", "accent": "#9a8a68", "pattern": "bands", "cell": 4.5, "amount": 0.55, "shape": "sphere", "size": [15, 14, 14], "at": [0, 54, 0], "color": "#d8c8a0"},
			{"name": "torso", "accent": "#9a8a68", "pattern": "bands", "cell": 4.5, "amount": 0.55, "shape": "sphere", "size": [17, 24, 16], "at": [0, 75, 0], "color": "#d8c8a0"},
			{"name": "band", "accent": "#8a7a58", "pattern": "mottle", "cell": 3, "parent": "torso", "shape": "cyl", "size": [16.6, 2, 15.6], "at": [0, -12, 0], "rot": [0, 0, 10], "color": "#b8a47c"},
			{"name": "band2", "accent": "#8a7a58", "pattern": "mottle", "cell": 3, "parent": "torso", "shape": "cyl", "size": [17.2, 2, 16.2], "at": [0, -4, 0], "rot": [0, 0, -10], "color": "#b8a47c"},
			{"name": "band3", "accent": "#8a7a58", "pattern": "mottle", "cell": 3, "parent": "torso", "shape": "cyl", "size": [17.0, 2, 16.0], "at": [0, 4, 0], "rot": [0, 0, 8], "color": "#b8a47c"},
			{"name": "collar", "accent": "#c8a43a", "pattern": "bands", "cell": 2, "amount": 0.9, "shape": "cyl", "size": [19, 5, 18], "at": [0, 93, 0], "color": "#2c3f8f"},
			{"name": "collar_gold", "shape": "cyl", "size": [19.6, 2, 18.6], "at": [0, 96, 0], "color": GOLD, "metal": true},
			{"name": "head", "accent": "#2c3f8f", "pattern": "bands", "cell": 5, "amount": 1.0, "shape": "sphere", "size": [15, 14, 15], "at": [1, 106, 0], "color": GOLD},
			{"name": "flap", "accent": "#2c3f8f", "pattern": "bands", "cell": 5, "amount": 1.0, "parent": "head", "shape": "box", "size": [6, 26, 5], "at": [-2, -16, 14], "color": GOLD, "metal": true, "mirror": true},
			{"name": "face", "accent": "#2a1e14", "pattern": "mottle", "cell": 3, "parent": "head", "shape": "sphere", "size": [9, 11, 10], "at": [9, -2, 0], "color": "#4a3a2a"},
			{"name": "eye", "parent": "head", "shape": "sphere", "size": [2.4, 2, 2], "at": [17, 0, 3.6], "color": "#6af0e0", "glow": true, "mirror": true},
			{"name": "beard", "parent": "head", "shape": "cyl", "size": [2.4, 9, 2.4], "at": [14, -16, 0], "color": GOLD, "metal": true},
			{"name": "cobra", "parent": "head", "shape": "cone", "size": [2, 7, 2], "at": [14, 10, 0], "color": GOLD, "metal": true},
			{"name": "cobra_head", "parent": "cobra", "shape": "sphere", "size": [2.6, 2.2, 2.6], "at": [0, 7, 0], "color": "#2c3f8f"},
			{"name": "arm", "accent": "#9a8a68", "pattern": "bands", "cell": 4.5, "amount": 0.55, "shape": "limb", "size": [5, 4.5, 22], "at": [0, 86, 17], "rot": [30, 0, 60], "color": "#d8c8a0", "mirror": true},
			{"name": "hand_glow", "parent": "arm", "shape": "sphere", "size": [5, 5, 5], "at": [0, -26, 0], "color": "#6af0e0", "glow": true, "only": ["cast"]},
			{"name": "crook", "accent": "#2c3f8f", "pattern": "bands", "cell": 5, "amount": 1.0, "parent": "arm", "shape": "limb", "size": [1.8, 1.8, 40], "at": [0, -22, 0], "rot": [0, 0, 160], "color": GOLD, "metal": true, "side": 1},
			{"name": "crook_hook", "parent": "crook", "shape": "ring", "size": [5, 1.6, 5], "at": [5, -40, 0], "rot": [90, 0, 0], "color": GOLD, "metal": true, "side": 1},
			{"name": "flail", "accent": "#2c3f8f", "pattern": "bands", "cell": 5, "amount": 1.0, "parent": "arm", "shape": "limb", "size": [1.8, 1.8, 18], "at": [0, -22, 0], "rot": [0, 0, 160], "color": GOLD, "metal": true, "side": -1},
			{"name": "lash", "parent": "flail", "shape": "limb", "size": [1.4, 1.1, 14], "at": [0, -18, 0], "rot": [0, 0, 150], "color": "#2c3f8f", "side": -1},
			{"name": "lash2", "parent": "flail", "shape": "limb", "size": [1.4, 1.1, 14], "at": [0, -18, 0], "rot": [20, 0, 160], "color": "#2c3f8f", "side": -1},
			{"name": "mark", "parent": "torso", "shape": "box", "size": [10, 2, 2], "at": [10, -6, 14], "rot": [0, 0, 45], "color": CURSE, "glow": true},
			{"name": "mark2", "parent": "torso", "shape": "box", "size": [10, 2, 2], "at": [10, -6, 14], "rot": [0, 0, -45], "color": CURSE, "glow": true},
			{"name": "kohl", "parent": "head", "shape": "box", "size": [1, 1, 5], "at": [17.2, -1.2, 7], "rot": [0, -25, 0], "color": "#140a08", "mirror": true},
			{"name": "queue", "parent": "head", "shape": "limb", "size": [5, 2.5, 14], "at": [-12, -4, 0], "rot": [0, 0, -20], "color": "#c8a43a", "accent": "#2c3f8f", "pattern": "bands", "cell": 4, "amount": 1.0},
			{"name": "scarab", "parent": "torso", "shape": "sphere", "size": [3, 4, 4], "at": [16.4, 9, 0], "color": "#3ad8b0", "glow": true},
			{"name": "scarab_wing", "parent": "torso", "shape": "box", "size": [1.2, 3, 7], "at": [16.2, 10, 4.5], "rot": [-25, 0, 0], "color": "#c8a43a", "metal": true, "mirror": true},
			{"name": "loose_wrap", "parent": "arm", "shape": "limb", "size": [1.6, 0.8, 16], "at": [0, -12, 3], "rot": [-60, 0, -90], "color": "#d8c8a0", "accent": "#9a8a68", "pattern": "bands", "cell": 3},
			{"name": "loose_wrap2", "parent": "hips", "shape": "limb", "size": [1.8, 0.8, 22], "at": [-10, -4, -10], "rot": [20, 0, -30], "color": "#c8b890", "accent": "#9a8a68", "pattern": "bands", "cell": 3},
			{"name": "eye_halo", "parent": "eye", "shape": "sphere", "size": [1.2, 1, 1], "at": [1.8, 0.6, 0.4], "color": "#e0fff8", "glow": true},
			{"name": "belt", "parent": "hips", "shape": "ring", "size": [14.6, 1.6, 13.6], "at": [0, 8, 0], "color": "#c8a43a", "accent": "#2c3f8f", "pattern": "bands", "cell": 1.2, "metal": true},
		],
		"anims": {
			"float": [["root", "py", 0.0, 4.0, 0.5, 0.0], ["wrap", "rz", 0.0, 12.0, 0.7, 0.0, 0.3], ["wrap2", "rz", 0.0, 10.0, 0.7, 0.4, 0.3],
				["arm", "rz", 0.0, 3.0, 0.5, 0.0]],
			"cast": [["arm", "rz", 75.0, 10.0, 2.0, 0.0], ["arm", "rx", -40.0, 0.0, 1.0, 0.0], ["root", "py", 0.0, 4.0, 0.5, 0.0],
				["wrap", "rz", 0.0, 18.0, 1.5, 0.0, 0.3], ["wrap2", "rz", 0.0, 16.0, 1.5, 0.4, 0.3], ["hand_glow", "s", 0.0, 0.3, 5.0, 0.0]],
			"hurt": [["root", "rz", 0.0, 4.0, 8.0, 0.0]],
		},
	},
	# ---------------------------------------------------------------- the Skeleton King (skeleton_king, 96x112)
	"boss_skeleton": {
		"stars": ["head", [0, 26, 0], 13],
		"parts": [
			{"name": "thigh", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "shape": "limb", "size": [3.6, 3, 20], "at": [0, 42, 8], "color": BONE, "mirror": true},
			{"name": "knee", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "parent": "thigh", "shape": "sphere", "size": [4, 4, 4], "at": [0, -20, 0], "color": BONE},
			{"name": "shin", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "parent": "thigh", "shape": "limb", "size": [3, 2.6, 19], "at": [0, -20, 0], "color": BONE},
			{"name": "foot", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "parent": "shin", "shape": "box", "size": [10, 3, 5], "at": [3, -20, 0], "color": BONE},
			{"name": "pelvis", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "shape": "sphere", "size": [10, 6, 12], "at": [0, 44, 0], "color": BONE},
			{"name": "spine", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "shape": "cyl", "size": [2.5, 14, 2.5], "at": [0, 52, 0], "color": BONE},
			{"name": "ribcage", "accent": "#3a1810", "pattern": "mottle", "cell": 5, "shape": "sphere", "size": [14, 17, 15], "at": [0, 68, 0], "color": "#1a1020"},
			{"name": "rib", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "parent": "ribcage", "shape": "cyl", "size": [13.2, 2, 14.0], "at": [0, -8, 0], "color": BONE},
			{"name": "rib2", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "parent": "ribcage", "shape": "cyl", "size": [14.7, 2, 15.7], "at": [0, -2, 0], "color": BONE},
			{"name": "rib3", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "parent": "ribcage", "shape": "cyl", "size": [14.4, 2, 15.4], "at": [0, 4, 0], "color": BONE},
			{"name": "rib4", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "parent": "ribcage", "shape": "cyl", "size": [12.1, 2, 12.9], "at": [0, 10, 0], "color": BONE},
			{"name": "sternum", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "parent": "ribcage", "shape": "box", "size": [2, 22, 3], "at": [13.5, 0, 0], "color": BONE},
			{"name": "heart", "parent": "ribcage", "shape": "sphere", "size": [5, 6, 5], "at": [11, 2, -4], "color": "#ff6a2a", "glow": true},
			{"name": "heart_core", "parent": "heart", "shape": "sphere", "size": [2.5, 3, 2.5], "at": [3, 0, 0], "color": "#ffb43a", "glow": true},
			{"name": "shoulder", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "shape": "sphere", "size": [5, 5, 5], "at": [0, 82, 15], "color": BONE, "mirror": true},
			{"name": "cape", "accent": "#24123a", "pattern": "mottle", "cell": 10, "amount": 0.6, "shape": "cape", "size": [40, 78], "at": [-12, 86, 0], "color": "#4a2a6a"},
			{"name": "cape_tear", "accent": "#24123a", "pattern": "mottle", "cell": 10, "amount": 0.6, "shape": "cone", "size": [5, 12, 5], "at": [-20, 8, 14], "rot": [180, 0, 0], "color": "#4a2a6a", "mirror": true},
			{"name": "cape_tear2", "accent": "#24123a", "pattern": "mottle", "cell": 10, "amount": 0.6, "shape": "cone", "size": [5, 14, 5], "at": [-24, 8, 0], "rot": [180, 0, 0], "color": "#4a2a6a"},
			{"name": "head", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "shape": "sphere", "size": [12, 12, 11], "at": [2, 96, 0], "color": BONE},
			{"name": "jaw", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "parent": "head", "shape": "box", "size": [9, 4, 14], "at": [3, -10, 0], "color": BONE},
			{"name": "socket", "parent": "head", "shape": "sphere", "size": [3.5, 4, 3], "at": [9, 1, 4.5], "color": "#140a14", "mirror": true},
			{"name": "socket_glow", "parent": "socket", "shape": "sphere", "size": [1.8, 1.8, 1.8], "at": [2, 0, 0], "color": "#ff3a2a", "glow": true},
			{"name": "nose", "parent": "head", "shape": "cone", "size": [1.2, 3, 1.2], "at": [11.5, -4, 0], "rot": [180, 0, 0], "color": "#140a14"},
			{"name": "crack", "parent": "head", "shape": "box", "size": [1.2, 7, 2], "at": [5, 8, -8], "rot": [-30, 0, 20], "color": "#8a7f6a"},
			{"name": "crown", "accent": "#7a5a18", "pattern": "bands", "cell": 2.2, "amount": 0.4, "parent": "head", "shape": "cyl", "size": [10, 7, 10], "at": [0, 12, 0], "color": GOLD, "metal": true},
			{"name": "spike", "parent": "crown", "shape": "cone", "size": [2.8, 9, 2.8], "at": [9.5, 3, 0], "rot": [0, 0, -15], "color": GOLD, "metal": true},
			{"name": "spike2", "parent": "crown", "shape": "cone", "size": [2.8, 9, 2.8], "at": [-9.5, 3, 0], "rot": [0, 0, 15], "color": GOLD, "metal": true},
			{"name": "spike3", "parent": "crown", "shape": "cone", "size": [2.8, 8, 2.8], "at": [0, 3, 9.5], "rot": [-15, 0, 0], "color": GOLD, "metal": true, "mirror": true},
			{"name": "gem", "parent": "crown", "shape": "sphere", "size": [2.8, 2.8, 2.4], "at": [10.4, 0, 0], "color": CURSE, "glow": true},
			{"name": "arm", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "shape": "limb", "size": [3, 2.6, 18], "at": [0, 82, 17], "rot": [-8, 0, 0], "color": BONE, "mirror": true},
			{"name": "fore", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "parent": "arm", "shape": "limb", "size": [2.6, 2.2, 16], "at": [0, -18, 0], "rot": [0, 0, 30], "color": BONE},
			{"name": "hand", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "parent": "fore", "shape": "sphere", "size": [3, 3, 3], "at": [0, -16, 0], "color": BONE},
			{"name": "sceptre", "accent": "#7a5a18", "pattern": "bands", "cell": 4, "amount": 0.6, "parent": "fore", "shape": "limb", "size": [1.8, 1.8, 62], "at": [0, -16, 0], "rot": [0, 0, 150], "color": GOLD, "metal": true, "side": 1},
			{"name": "sceptre_skull", "accent": "#9a8e74", "pattern": "mottle", "cell": 4.5, "amount": 0.45, "parent": "sceptre", "shape": "sphere", "size": [5, 5, 5], "at": [0, -64, 0], "color": BONE, "side": 1},
			{"name": "sceptre_glow", "parent": "sceptre_skull", "shape": "sphere", "size": [2, 2, 2], "at": [4, 1, 2], "color": "#ff8a6a", "glow": true, "side": 1},
			{"name": "mark", "shape": "box", "size": [10, 2, 2], "at": [-16, 30, 16], "rot": [0, 0, 45], "color": CURSE, "glow": true},
			{"name": "mark2", "shape": "box", "size": [10, 2, 2], "at": [-16, 30, 16], "rot": [0, 0, -45], "color": CURSE, "glow": true},
			{"name": "lining", "shape": "cape", "size": [34, 70], "at": [-9.5, 85, 0], "color": "#6a1a2a", "accent": "#3a0a14", "pattern": "mottle", "cell": 8},
			{"name": "clasp", "shape": "sphere", "size": [3, 3, 3], "at": [-4, 86, 12], "color": "#c8a43a", "accent": "#7a5a18", "metal": true, "mirror": true},
			{"name": "clasp_chain", "shape": "ring", "size": [12, 0.7, 12], "at": [-4, 86, 0], "rot": [0, 0, 80], "color": "#c8a43a", "metal": true},
			{"name": "cape_tear3", "shape": "cone", "size": [4, 11, 4], "at": [-16, 10, 20], "rot": [180, 0, 0], "color": "#4a2a6a", "accent": "#24123a", "mirror": true},
			{"name": "tooth", "parent": "jaw", "shape": "cone", "size": [1.1, 2.4, 1.1], "at": [4.4, 1.8, 0], "color": "#d8ccb4", "mirror": false},
			{"name": "tooth2", "parent": "jaw", "shape": "cone", "size": [1.1, 2.4, 1.1], "at": [4.2, 1.8, 3], "color": "#d8ccb4", "mirror": true},
			{"name": "jewel", "parent": "crown", "shape": "sphere", "size": [2, 2.2, 2], "at": [7.5, 0, 7.5], "color": "#3a9ad0", "accent": "#1a4a7a", "mirror": true},
			{"name": "vertebra", "parent": "spine", "shape": "sphere", "size": [3.4, 2.2, 3.4], "at": [0, -3, 0], "color": "#d8ccb4", "accent": "#9a8e74"},
			{"name": "vertebra2", "parent": "spine", "shape": "sphere", "size": [3.4, 2.2, 3.4], "at": [0, 3, 0], "color": "#d8ccb4", "accent": "#9a8e74"},
			{"name": "sceptre_band", "parent": "sceptre", "shape": "ring", "size": [2.4, 0.9, 2.4], "at": [0, -50, 0], "color": "#e0c060", "metal": true, "side": 1},
			{"name": "pauldron", "parent": "shoulder", "shape": "sphere", "size": [6.5, 3, 6.5], "at": [0, 3, 0], "color": "#c8a43a", "accent": "#7a5a18", "metal": true},
			{"name": "ember_halo", "parent": "heart", "shape": "sphere", "size": [3, 3.4, 3], "at": [-2, 3, 2], "color": "#ff8a3a", "glow": true},
		],
		"anims": {
			"walk": [["thigh", "rz", 0.0, 22.0, 1.3, 0.0, 0.5], ["shin", "rz", -8.0, 8.0, 1.3, 0.25, 0.5], ["arm", "rz", 0.0, 12.0, 1.3, 0.5, 0.5],
				["root", "py", 0.0, 1.2, 2.6, 0.0], ["head", "rz", 0.0, 3.0, 1.3, 0.0]],
			"throw": [["arm", "rz", -60.0, 90.0, 2.0, 0.0, 0.5], ["root", "ry", 0.0, 6.0, 2.0, 0.0]],
			"pile": [["thigh", "rz", 0.0, 85.0, 4.0, 0.0, 0.0, "r"], ["root", "py", 0.0, -30.0, 4.0, 0.0, 0.0, "r"],
				["root", "rz", 0.0, 25.0, 4.0, 0.0, 0.0, "r"], ["head", "rz", 0.0, 50.0, 4.0, 0.0, 0.0, "r"],
				["arm", "rz", 0.0, 60.0, 4.0, 0.0, 0.0, "r"], ["head", "rx", 0.0, 4.0, 3.0, 0.0]],
			"rise": [["thigh", "rz", 85.0, -85.0, 2.0, 0.0, 0.0, "r"], ["root", "py", -30.0, 30.0, 2.0, 0.0, 0.0, "r"],
				["root", "rz", 25.0, -25.0, 2.0, 0.0, 0.0, "r"], ["head", "rz", 50.0, -50.0, 2.0, 0.0, 0.0, "r"],
				["arm", "rz", 60.0, -60.0, 2.0, 0.0, 0.0, "r"]],
			"hurt": [["root", "rz", 0.0, 4.0, 8.0, 0.0]],
		},
	},
	# ---------------------------------------------------------------- the Mothership (mothership, 160x84)
	"boss_chicken": {
		"stars": ["head", [0, 34, 0], 20],
		"parts": [
			{"name": "body", "accent": "#d8cdb6", "pattern": "speckle", "cell": 6, "amount": 0.45, "shape": "sphere", "size": [46, 40, 38], "at": [0, 92, 0], "color": "#f6f1e4"},
			{"name": "chest", "accent": "#c8bca4", "pattern": "bands", "cell": 5, "amount": 0.35, "parent": "body", "shape": "sphere", "size": [30, 28, 30], "at": [16, -8, 0], "color": "#efe6d2"},
			{"name": "belly", "accent": "#b8ab92", "pattern": "mottle", "cell": 7, "parent": "body", "shape": "sphere", "size": [34, 18, 30], "at": [2, -24, 0], "color": "#e0d6c0"},
			{"name": "cape", "accent": "#7a1426", "pattern": "mottle", "cell": 9, "amount": 0.4, "parent": "body", "shape": "sphere", "size": [20, 44, 44], "at": [-30, 8, 0], "color": "#b8243a"},
			{"name": "ermine", "accent": "#1a1018", "pattern": "speckle", "cell": 3, "amount": 0.6, "parent": "body", "shape": "ring", "size": [30, 6, 30], "at": [2, 30, 0], "color": "#fbf8ee"},
			{"name": "wing", "accent": "#a89a80", "pattern": "bands", "cell": 4, "amount": 0.5, "parent": "body", "shape": "sphere", "size": [30, 22, 9], "at": [-6, 2, 36], "color": "#e4dac4", "mirror": true},
			{"name": "wing_tip", "accent": "#8a7c64", "pattern": "bands", "cell": 3, "amount": 0.5, "parent": "wing", "shape": "cone", "size": [8, 22, 5], "at": [-22, -6, 2], "rot": [0, 0, 110], "color": "#d8cdb6"},
			{"name": "leg", "accent": "#b86a1a", "pattern": "bands", "cell": 3, "amount": 0.45, "shape": "limb", "size": [8, 7, 54], "at": [6, 62, 16], "color": "#f0a03a", "mirror": true},
			{"name": "toe", "accent": "#b86a1a", "pattern": "bands", "cell": 2, "amount": 0.4, "parent": "leg", "shape": "cone", "size": [3.6, 16, 3.6], "at": [10, -53, 0], "rot": [0, 0, -95], "color": "#f0a03a"},
			{"name": "toe2", "accent": "#b86a1a", "pattern": "bands", "cell": 2, "amount": 0.4, "parent": "leg", "shape": "cone", "size": [3.4, 14, 3.4], "at": [8, -53, 6], "rot": [-25, 0, -95], "color": "#f0a03a"},
			{"name": "toe3", "accent": "#b86a1a", "pattern": "bands", "cell": 2, "amount": 0.4, "parent": "leg", "shape": "cone", "size": [3.2, 11, 3.2], "at": [-6, -53, 0], "rot": [0, 0, 95], "color": "#e8902a"},
			{"name": "spur", "parent": "leg", "shape": "cone", "size": [2.6, 8, 2.6], "at": [-4, -40, 0], "rot": [0, 0, 110], "color": "#d88a2a", "accent": "#8a4a12"},
			{"name": "knee", "parent": "leg", "shape": "sphere", "size": [7, 7, 7], "at": [0, -22, 0], "color": "#e8962e", "accent": "#a85a14", "pattern": "bands", "cell": 2},
			{"name": "neck", "accent": "#d8cdb6", "pattern": "bands", "cell": 4, "amount": 0.3, "shape": "sphere", "size": [17, 26, 17], "at": [30, 128, 0], "color": "#f6f1e4"},
			{"name": "head", "accent": "#d8cdb6", "pattern": "speckle", "cell": 4, "amount": 0.35, "shape": "sphere", "size": [22, 21, 20], "at": [42, 152, 0], "color": "#f6f1e4"},
			{"name": "beak", "accent": "#b06a1a", "pattern": "bands", "cell": 2.5, "amount": 0.4, "parent": "head", "shape": "cone", "size": [7, 18, 6], "at": [26, -2, 0], "rot": [0, 0, -90], "color": "#f0a03a"},
			{"name": "wattle", "accent": "#a81a22", "pattern": "mottle", "cell": 2.5, "amount": 0.4, "parent": "head", "shape": "sphere", "size": [5, 10, 4], "at": [18, -16, 0], "color": "#e8343a"},
			{"name": "comb", "accent": "#a81a22", "pattern": "mottle", "cell": 3, "amount": 0.35, "parent": "head", "shape": "sphere", "size": [7, 9, 4], "at": [-6, 20, 0], "color": "#e8343a"},
			{"name": "comb2", "accent": "#a81a22", "pattern": "mottle", "cell": 3, "amount": 0.35, "parent": "head", "shape": "sphere", "size": [8, 11, 4], "at": [4, 23, 0], "color": "#e8343a"},
			{"name": "comb3", "accent": "#a81a22", "pattern": "mottle", "cell": 3, "amount": 0.35, "parent": "head", "shape": "sphere", "size": [7, 9, 4], "at": [14, 20, 0], "color": "#e8343a"},
			{"name": "crown", "accent": "#7a5a18", "pattern": "bands", "cell": 3.2, "amount": 0.5, "parent": "head", "shape": "cyl", "size": [15, 7, 15], "at": [0, 31, 0], "color": GOLD, "metal": true},
			{"name": "crown_spike", "accent": "#8a6a20", "pattern": "mottle", "cell": 3, "parent": "crown", "shape": "cone", "size": [3.6, 10, 3.6], "at": [14, 5, 0], "color": GOLD, "metal": true},
			{"name": "crown_spike2", "accent": "#8a6a20", "pattern": "mottle", "cell": 3, "parent": "crown", "shape": "cone", "size": [3.4, 9, 3.4], "at": [3, 5, 13], "color": GOLD, "metal": true, "mirror": true},
			{"name": "crown_spike3", "accent": "#8a6a20", "pattern": "mottle", "cell": 3, "parent": "crown", "shape": "cone", "size": [3.2, 8, 3.2], "at": [-11, 5, 8], "color": GOLD, "metal": true, "mirror": true},
			{"name": "crown_gem", "parent": "crown", "shape": "sphere", "size": [2.6, 3, 2.6], "at": [15, 0, 0], "color": "#3a9ad0", "accent": "#1a4a7a"},
			{"name": "eye", "parent": "head", "shape": "sphere", "size": [4.4, 4.6, 3], "at": [12, 6, 15], "color": "#fff6d0", "mirror": true},
			{"name": "pupil", "parent": "eye", "shape": "sphere", "size": [2.4, 2.8, 2], "at": [2, 0, 1.6], "color": INK_HEX},
			{"name": "brow", "parent": "head", "shape": "sphere", "size": [6, 2.4, 3], "at": [12, 12, 15], "rot": [-20, 0, -18], "color": "#c8bca4", "accent": "#8a7c64", "mirror": true},
			{"name": "tail", "accent": "#c8bca4", "pattern": "bands", "cell": 5, "amount": 0.4, "shape": "cone", "size": [10, 44, 8], "at": [-40, 118, 0], "rot": [0, 0, 28], "color": "#f6f1e4"},
			{"name": "tail2", "accent": "#c8bca4", "pattern": "bands", "cell": 5, "amount": 0.4, "shape": "cone", "size": [9, 40, 7], "at": [-40, 114, 12], "rot": [-18, 0, 40], "color": "#efe6d2", "mirror": true},
			{"name": "tail3", "accent": "#c8bca4", "pattern": "bands", "cell": 5, "amount": 0.4, "shape": "cone", "size": [8, 34, 6], "at": [-42, 108, 20], "rot": [-34, 0, 54], "color": "#f6f1e4", "mirror": true},
			{"name": "tail_tip", "parent": "tail", "shape": "sphere", "size": [5, 6, 5], "at": [0, 44, 0], "color": GOLD, "accent": "#8a6a20", "metal": true},
			{"name": "tail_tip2", "parent": "tail2", "shape": "sphere", "size": [4.4, 5.4, 4.4], "at": [0, 40, 0], "color": GOLD, "accent": "#8a6a20", "metal": true},
			{"name": "tail_tip3", "parent": "tail3", "shape": "sphere", "size": [4, 5, 4], "at": [0, 34, 0], "color": GOLD, "accent": "#8a6a20", "metal": true},
		],
		"anims": {
			"strut": [["leg", "rz", 0.0, 24.0, 1.4, 0.0, 0.5], ["root", "py", 0.0, 2.4, 2.8, 0.0], ["neck", "px", 0.0, 4.0, 2.8, 0.0], ["head", "px", 0.0, 6.0, 2.8, 0.1],
				["wing", "rx", 0.0, 6.0, 1.4, 0.0], ["tail", "rz", 0.0, 6.0, 1.4, 0.2]],
			"peck": [["leg", "rz", 0.0, 34.0, 3.0, 0.0, 0.5], ["root", "py", 0.0, 3.2, 6.0, 0.0], ["head", "px", 14.0, 8.0, 6.0, 0.0], ["head", "py", -22.0, 6.0, 6.0, 0.0],
				["neck", "px", 6.0, 3.0, 6.0, 0.0], ["root", "rz", -8.0, 0.0, 1.0, 0.0]],
			"flap": [["wing", "rx", -40.0, 38.0, 3.0, 0.0], ["root", "py", 4.0, 3.0, 3.0, 0.0], ["tail", "rz", 10.0, 8.0, 3.0, 0.0], ["head", "py", 4.0, 2.0, 3.0, 0.0]],
			"slam": [["root", "sy", -0.18, 0.0, 1.0, 0.0], ["root", "sx", 0.12, 0.0, 1.0, 0.0], ["root", "sz", 0.12, 0.0, 1.0, 0.0], ["wing", "rx", -20.0, 0.0, 1.0, 0.0]],
			"lay": [["root", "sy", -0.08, 0.05, 1.6, 0.0], ["head", "rz", 10.0, 6.0, 1.6, 0.0], ["tail", "rz", 18.0, 6.0, 1.6, 0.0]],
			"dazed": [["head", "rz", 0.0, 14.0, 0.8, 0.0], ["root", "rz", 0.0, 4.0, 0.8, 0.25], ["wing", "rx", -10.0, 6.0, 0.8, 0.0], ["root", "sy", -0.06, 0.0, 1.0, 0.0]],
			"hurt": [["root", "rz", 0.0, 6.0, 7.0, 0.0], ["wing", "rx", -30.0, 10.0, 7.0, 0.0]],
		},
	},
	"boss_ufo": {
		"parts": [
			{"name": "hull", "accent": "#3a4058", "pattern": "speckle", "cell": 3, "amount": 0.6, "shape": "sphere", "size": [76, 13, 76], "at": [0, 30, 0], "color": "#5a6078"},
			{"name": "rim", "accent": "#2a3044", "pattern": "bands", "cell": 2, "amount": 0.5, "shape": "ring", "size": [76, 5, 76], "at": [0, 30, 0], "color": "#4a5068"},
			{"name": "rib", "accent": "#2a3044", "pattern": "bands", "cell": 2, "amount": 0.5, "shape": "ring", "size": [52, 2, 52], "at": [0, 39, 0], "color": "#6a7090"},
			{"name": "rib2", "accent": "#2a3044", "pattern": "bands", "cell": 2, "amount": 0.5, "shape": "ring", "size": [36, 2, 36], "at": [0, 42, 0], "color": "#6a7090"},
			{"name": "under", "accent": "#14161f", "pattern": "mottle", "cell": 8, "shape": "sphere", "size": [58, 12, 58], "at": [0, 22, 0], "color": "#2a2c3e"},
			{"name": "vent", "parent": "under", "shape": "ring", "size": [30, 2, 30], "at": [0, -8, 0], "color": "#1a1c28"},
			{"name": "lights", "shape": "box", "size": [0.1, 0.1, 0.1], "at": [0, 30, 0], "color": "#2a2c3e"},
			{"name": "light", "parent": "lights", "shape": "sphere", "size": [4.5, 3.5, 4.5], "at": [72, 0, 0], "color": "#f2c84b", "glow": true},
			{"name": "light2", "parent": "lights", "shape": "sphere", "size": [4.5, 3.5, 4.5], "at": [51, 0, 51], "color": "#ff5ad8", "glow": true},
			{"name": "light3", "parent": "lights", "shape": "sphere", "size": [4.5, 3.5, 4.5], "at": [0, 0, 72], "color": "#7fe0ff", "glow": true},
			{"name": "light4", "parent": "lights", "shape": "sphere", "size": [4.5, 3.5, 4.5], "at": [-51, 0, 51], "color": "#f2c84b", "glow": true},
			{"name": "light5", "parent": "lights", "shape": "sphere", "size": [4.5, 3.5, 4.5], "at": [-72, 0, 0], "color": "#ff5ad8", "glow": true},
			{"name": "light6", "parent": "lights", "shape": "sphere", "size": [4.5, 3.5, 4.5], "at": [-51, 0, -51], "color": "#7fe0ff", "glow": true},
			{"name": "light7", "parent": "lights", "shape": "sphere", "size": [4.5, 3.5, 4.5], "at": [0, 0, -72], "color": "#f2c84b", "glow": true},
			{"name": "light8", "parent": "lights", "shape": "sphere", "size": [4.5, 3.5, 4.5], "at": [51, 0, -51], "color": "#ff5ad8", "glow": true},
			{"name": "pilot", "accent": "#5a6a4e", "pattern": "mottle", "cell": 2.6, "amount": 0.65, "shape": "sphere", "size": [14, 13, 14], "at": [0, 49, 0], "color": "#8a9a7a"},
			{"name": "vein", "parent": "pilot", "shape": "box", "size": [1.2, 10, 2], "at": [-4, 6, 9], "rot": [30, 0, 30], "color": "#5a6a4e", "mirror": true},
			{"name": "eye", "parent": "pilot", "shape": "sphere", "size": [2.8, 2.6, 2.4], "at": [13, 1, 0], "color": "#d8f04a", "glow": true},
			{"name": "eye2", "parent": "pilot", "shape": "sphere", "size": [2.4, 2.2, 2.2], "at": [11, 5, 5.5], "color": "#d8f04a", "glow": true, "mirror": true},
			{"name": "eye3", "parent": "pilot", "shape": "sphere", "size": [2, 2, 2], "at": [8, 9, 3], "color": "#d8f04a", "glow": true, "mirror": true},
			{"name": "dome", "shape": "sphere", "size": [27, 24, 27], "at": [0, 41, 0], "color": "#9fe8c8", "glass": true},
			{"name": "hatch", "shape": "cyl", "size": [16, 2, 16], "at": [0, 10, 0], "color": "#c8ff8a", "glow": true, "only": ["beam"]},
			{"name": "mark", "parent": "hull", "shape": "box", "size": [12, 2.4, 2], "at": [14, 3, 73], "rot": [0, 0, 45], "color": CURSE, "glow": true},
			{"name": "mark2", "parent": "hull", "shape": "box", "size": [12, 2.4, 2], "at": [14, 3, 73], "rot": [0, 0, -45], "color": CURSE, "glow": true},
			{"name": "dome_ring", "shape": "ring", "size": [27, 2.4, 27], "at": [0, 40, 0], "color": "#8a90a8", "accent": "#4a5068", "metal": true},
			{"name": "antenna", "shape": "limb", "size": [1.2, 0.8, 16], "at": [-20, 44, 0], "rot": [0, 0, 165], "color": "#8a90a8", "accent": "#4a5068", "metal": true},
			{"name": "antenna_tip", "parent": "antenna", "shape": "sphere", "size": [2.2, 2.2, 2.2], "at": [0, -17, 0], "color": "#ff5ad8", "glow": true},
			{"name": "port", "parent": "hull", "shape": "sphere", "size": [3.4, 2.6, 3.4], "at": [42, 7, 22], "color": "#7fe0ff", "glow": true, "mirror": true},
			{"name": "port2", "parent": "hull", "shape": "sphere", "size": [3.4, 2.6, 3.4], "at": [-42, 7, 22], "color": "#7fe0ff", "glow": true, "mirror": true},
			{"name": "port3", "parent": "hull", "shape": "sphere", "size": [3.4, 2.6, 3.4], "at": [0, 7, 47], "color": "#7fe0ff", "glow": true, "mirror": true},
			{"name": "vent2", "parent": "under", "shape": "ring", "size": [44, 1.6, 44], "at": [0, -4, 0], "color": "#3a3e52", "accent": "#14161f"},
			{"name": "fin", "shape": "box", "size": [18, 6, 2], "at": [-70, 34, 0], "rot": [0, 0, 10], "color": "#6a7090", "accent": "#3a4058", "pattern": "bands", "cell": 2},
		],
		"anims": {
			"fly": [["lights", "ry", 0.0, 0.0, 0.25, 0.0, 0.0, "spin"], ["root", "rz", 0.0, 3.0, 0.6, 0.0], ["root", "py", 0.0, 3.0, 0.6, 0.25],
				["pilot", "ry", 0.0, 20.0, 0.3, 0.0]],
			"beam": [["lights", "ry", 0.0, 0.0, 0.7, 0.0, 0.0, "spin"], ["hatch", "s", 0.0, 0.15, 4.0, 0.0], ["root", "rz", 0.0, 1.0, 0.6, 0.0],
				["pilot", "py", -2.0, 0.0, 1.0, 0.0]],
			"hurt": [["root", "rz", 0.0, 4.0, 8.0, 0.0], ["lights", "ry", 0.0, 0.0, 2.0, 0.0, 0.0, "spin"]],
		},
	},
}

enum Tone { NORMAL, PALE, RED }

## The bosses' surfaces: the figures' smooth toon light (RigModel.SOFT_GLSL's idea, with a broader, dimmer
## highlight so nothing looks like plastic), over a surface that's never one flat colour - a fine grain
## everywhere, the part's pattern in its accent colour, undersides sinking toward the accent, and halftone dots
## in the shadows, as the ink sprites have. Patterns are laid in the part's own sprite pixels (they ride with
## it). Plain uniforms, one material per look: instance uniforms come out black in a browser's WebGL.
const BOSS_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 tint = vec3(1.0);
uniform vec3 accent = vec3(0.4);
uniform float metal = 0.0;
uniform float glow = 0.0;
uniform int pattern = 0;
uniform float cell = 10.0;
uniform float amount = 0.5;
uniform float coat = 0.0;  // (a grown-up pet: 1 every colour in turn, moving slowly through it; 2 crystal; 3 a starry sky; 4 heavenly. PetGrowth.coat_kind)
varying vec3 v_pos;
uniform float far_fade = 0.0;   // (a model that turns into its billboard far off: it dissolves away over the
uniform float fade_band = 2.0;  //  last fade_band before far_fade, its sprite fading in as it goes; 0: never)
uniform float swap_k = 0.0;  // (this model's own way through its swap: BossModel.set_swap, on its own copy while it swaps)
float fade_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float fade_noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(fade_hash(i), fade_hash(i + vec3(1, 0, 0)), f.x), mix(fade_hash(i + vec3(0, 1, 0)), fade_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(fade_hash(i + vec3(0, 0, 1)), fade_hash(i + vec3(1, 0, 1)), f.x), mix(fade_hash(i + vec3(0, 1, 1)), fade_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
// how far through its dissolve this bit is: < 0 whole, > 0 gone (and just under 0, the glowing edge)
float fade_left(vec3 fp, vec3 node, vec3 cam) {
	if (far_fade <= 0.0) return -1.0;
	float k = clamp((swap_k - 0.4) / 0.6, 0.0, 1.0);  // (Styles.MODEL_FROM: the sprite's in first)
	if (k <= 0.0) return -1.0;
	return k * 1.12 - (fade_noise(fp * 0.32) * 0.7 + fade_noise(fp * 1.1) * 0.3);
}

void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_pos = VERTEX * s / 0.02;
}
float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float cell_edge(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int a = -1; a <= 1; a++) {
		for (int b = -1; b <= 1; b++) {
			for (int c = -1; c <= 1; c++) {
				vec3 g = vec3(float(a), float(b), float(c));
				vec3 o = vec3(hash3(i + g), hash3(i + g + 19.1), hash3(i + g + 47.7));
				float d = length(g + o - f);
				if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
			}
		}
	}
	return d2 - d1;
}
vec3 srgb_to_linear(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;  // (the browser's renderer draws these colours as they are: made linear, they came out dark)
#else
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
#endif
}
void fragment() {
	float gone = fade_left(v_pos, NODE_POSITION_WORLD, CAMERA_POSITION_WORLD);
	if (gone > 0.0) discard;
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) n = -n;
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	if (glow > 0.5) {
		ALBEDO = srgb_to_linear(tint) * 1.25 + 0.06;
	} else {
		vec3 p = v_pos / max(cell, 0.1);
		vec3 base = tint * (0.9 + 0.2 * (vnoise(v_pos * 0.45) * 0.6 + vnoise(v_pos * 1.6) * 0.4));
		float k = 0.0;
		if (pattern == 1) {
			k = smoothstep(0.42, 0.68, vnoise(p) * 0.65 + vnoise(p * 2.7) * 0.35);
		} else if (pattern == 2) {
			k = 1.0 - smoothstep(0.03, 0.2, cell_edge(p));
			base *= 0.92 + 0.16 * hash3(floor(p));
		} else if (pattern == 3) {
			float f = fract(v_pos.y / max(cell, 0.1) + vnoise(v_pos * 0.3) * 0.15);
			k = smoothstep(0.42, 0.52, f) * (1.0 - smoothstep(0.9, 1.0, f));
		} else if (pattern == 4) {
			k = smoothstep(0.72, 0.8, vnoise(p * 1.7));
		} else if (pattern == 5) {
			float facet = floor(vnoise(p + n * 1.5) * 4.0) / 4.0;
			base *= 0.86 + 0.28 * facet;
			k = smoothstep(0.6, 0.66, vnoise(p * 2.0 + n));
		}
		base = mix(base, accent, clamp(k * amount, 0.0, 1.0));
		base = mix(base, accent * 0.85, (1.0 - smoothstep(-0.75, 0.35, up)) * 0.4);
		if (coat > 3.5) {  // (pearl white, warm gold light moving through it)
			float warm = 0.5 + 0.5 * sin(v_pos.y * 0.55 + v_pos.x * 0.2 - TIME * 1.1);
			base = mix(vec3(1.0, 0.985, 0.95), vec3(1.0, 0.87, 0.56), warm * 0.55) * (0.74 + 0.28 * dot(base, vec3(0.3, 0.59, 0.11)));
		} else if (coat > 2.5) {  // (the night sky: violet clouds of light, little stars that twinkle)
			vec3 g = v_pos / 1.7;
			float r = hash3(floor(g));
			float star = step(0.84, r) * smoothstep(0.46, 0.12, length(fract(g) - 0.5)) * (0.55 + 0.45 * sin(TIME * 3.0 + r * 60.0));
			base = mix(vec3(0.17, 0.14, 0.5), vec3(0.64, 0.3, 0.8), vnoise(v_pos * 0.22 + vec3(0.0, TIME * 0.12, 0.0))) * (0.66 + 0.5 * dot(base, vec3(0.3, 0.59, 0.11)));
			base += star * vec3(1.0, 0.94, 0.7);
		} else if (coat > 1.5) {  // (cut like a gem: facets, each its own light, glinting in turn)
			float facet = floor(vnoise(v_pos * 0.34 + n * 1.3) * 6.0) / 6.0;
			base = mix(vec3(0.3, 0.68, 0.96), vec3(0.93, 1.0, 1.0), facet) * (0.62 + 0.5 * dot(base, vec3(0.3, 0.59, 0.11)));
			base += smoothstep(0.88, 1.0, sin(TIME * 1.7 + facet * 29.0 + v_pos.y * 0.25)) * 0.28;
		} else if (coat > 0.5) {
			vec3 hue = clamp(abs(fract(v_pos.y * 0.09 + v_pos.x * 0.03 - TIME * 0.12 + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
			base = mix(base, mix(vec3(1.0), hue, 0.62) * (0.45 + 0.6 * dot(base, vec3(0.3, 0.59, 0.11))), 0.9);
		}
		vec3 l = normalize(vec3(-0.62, 0.68, 0.42));
		vec3 h = normalize(l + vec3(0.0, 0.0, 1.0));
		float d = dot(l, n);
		vec3 c = mix(base * vec3(0.5, 0.46, 0.62), base * 0.97, smoothstep(-0.35, 0.65, d));  // (lifted: linear light deepens shadows)
		float spec = pow(max(dot(h, n), 0.0), 36.0) * 0.12;
		if (metal > 0.5) {
			vec3 env = up > 0.0 ? mix(vec3(0.55, 0.58, 0.68), vec3(1.2), up) : mix(vec3(0.36, 0.3, 0.32), vec3(0.12), -up);
			c = base * env * mix(0.8, 1.12, smoothstep(-0.4, 0.8, d));
			spec = pow(max(dot(h, n), 0.0), 30.0) * 0.8;
		}
		float rim = pow(1.0 - max(n.z, 0.0), 3.0) * 0.18;
		c += vec3(spec) + base * rim;
		vec2 dot_at = mod(FRAGCOORD.xy, 5.0) - 2.5;  // halftone in the shadows (the ink sprites')
		float shade = 1.0 - smoothstep(-0.45, 0.15, d);
		if (length(dot_at) < 1.7 * shade) c *= 0.86;
		// The colours are the sprites' (sRGB): into linear light so they show as drawn, not paler; and kept
		// under the map's glow threshold, so a light body (a pastel sprout) doesn't bloom to white.
		ALBEDO = srgb_to_linear(min(c, vec3(1.0)));
	}
	if (gone > -0.07) ALBEDO = mix(ALBEDO, srgb_to_linear(vec3(1.0, 0.95, 0.75)), 0.85);  // (the dissolve's bright edge)
}
"""

static var _meshes := {}      # shape key -> Mesh
static var _materials := {}   # [colour, metal, glow, tone] -> ShaderMaterial
static var _fill: Shader
static var _hull: Shader
static var _glass: StandardMaterial3D

var type := ""
var base_scale := UNIT  # (a model drawn at another size than its sprite's pixels: "scale")
var anim := ""
var anim_t := 0.0
var sync_u := -1.0        # where the sprite is in its looping animation (0..1), -1 not looping
var sync_period := 0.0    # ...and how long its loop takes
var _blend_t := 99.0
var _from := {}           # Node3D -> Transform3D: the pose a new animation crossfades from
const BLEND := 0.16
var _root: Node3D
var _pivots := {}           # name -> [Node3D...] (a mirrored part: both)
var _rest := {}             # Node3D -> Transform3D
var _mirrored := {}         # Node3D -> true (the mirror copy: its x and y turns and z offsets flip)
var _shows := {}            # Node3D -> [only, hide]
var _paint: Array = []      # [MeshInstance3D, colour, metal, glow]
var _tone := Tone.NORMAL
var _stars: Node3D
var _yaw := 0.0
var dazed := false        # reeling (MapEnemies): stars circle its head, whatever it's playing
var stars_at := 0.0       # ...this high (model px), for a model without its own star spot
var _punch := 0.0         # a squash-stretch pulse (a hit, a landing) still running
var _death := 0.0         # dying: how far through (0..1); _flat: squashed, else flipped over
var _dying := false
var _flat := false
var _ink := 1.0           # its outlines' weight (a small model's are thinner, as its sprite's: "ink")


static func has_model(t: String) -> bool:
	return MODELS.has(t) or EnemyModels.MODELS.has(t) or PropModels.has(t) or GearModels.has(t)


static var _defs := {}


## A model's definition with its shortcuts worked out: what it's "like", its eyes and its mark, as parts.
static func def_of(key: String) -> Dictionary:
	if _defs.has(key):
		return _defs[key]
	var raw: Dictionary = MODELS.get(key, EnemyModels.MODELS.get(key, {}))
	if raw.is_empty():
		raw = PropModels.raw(key)
	if raw.is_empty():
		raw = GearModels.raw(key)
	var d: Dictionary = raw.duplicate(true)
	if raw.has("like"):
		var base: Dictionary = def_of(str(raw.like)).duplicate(true)
		var recolor: Dictionary = raw.get("recolor", {})
		var drop: Array = raw.get("drop", [])
		var parts: Array = []
		for part: Dictionary in base.get("parts", []):
			if drop.has(str(part.name)):
				continue
			for k in ["color", "accent"]:
				if part.has(k) and recolor.has(str(part[k])):
					part[k] = recolor[str(part[k])]
			parts.append(part)
		parts.append_array(raw.get("extra", []))
		d = base
		d.parts = parts
		var anims: Dictionary = base.get("anims", {})
		anims.merge(raw.get("anims", {}), true)
		d.anims = anims
		for k in ["scale", "stars", "ink"]:
			if raw.has(k):
				d[k] = raw[k]
		_defs[key] = d
		return d
	var parts: Array = d.get("parts", [])
	for e: Dictionary in d.get("eyes", []):
		var n := str(e.get("name", "eye"))
		var r := float(e.size)
		var white := str(e.get("white", "#f4f0e4"))
		parts.append({"name": n, "parent": e.get("parent", "root"), "shape": "sphere", "size": [r * 0.8, r, r], "at": e.at,
			"color": white, "accent": "#a8a0a8", "mirror": bool(e.get("mirror", true))})
		if str(e.get("iris", "")) != "":
			parts.append({"name": n + "_iris", "parent": n, "shape": "sphere", "size": [r * 0.42, r * 0.66, r * 0.66],
				"at": [r * 0.5, 0, 0], "color": e.iris, "glow": bool(e.get("glow", false))})
		if bool(e.get("pupil", true)):
			parts.append({"name": n + "_pupil", "parent": n, "shape": "sphere", "size": [r * 0.22, r * 0.4, r * 0.34],
				"at": [r * 0.78, 0, 0], "color": INK_HEX})
		parts.append({"name": n + "_glint", "parent": n, "shape": "sphere", "size": [r * 0.17, r * 0.17, r * 0.17],
			"at": [r * 0.82, r * 0.34, -r * 0.18], "color": "#ffffff", "glow": true})
	if d.has("saddle"):  # (a mount's saddle, from PropModels.SADDLE, set where it sits)
		var at: Array = d.saddle
		for sp: Dictionary in PropModels.SADDLE:
			var part := sp.duplicate(true)
			if not part.has("parent"):
				part.at = at
			parts.append(part)
	if d.has("mark"):
		var m: Array = d.mark
		for k in 2:
			parts.append({"name": "mark%d" % k, "parent": m[0], "shape": "box", "size": [float(m[2]), float(m[2]) * 0.24, 0.8],
				"at": m[1], "rot": [0, 0, 45 if k == 0 else -45], "color": CURSE, "glow": true})
	d.parts = parts
	_defs[key] = d
	return d


func _init(p_type: String) -> void:
	type = p_type
	name = "BossModel_%s" % type
	base_scale = UNIT * float(def_of(type).get("scale", 1.0))
	_ink = float(def_of(type).get("ink", 1.0))
	scale = Vector3.ONE * base_scale
	_root = Node3D.new()
	_root.name = "root"
	add_child(_root)
	_pivots["root"] = [_root]
	_rest[_root] = Transform3D.IDENTITY
	var def: Dictionary = def_of(type)
	for part: Dictionary in def.get("parts", []):
		_add(part)
	var st: Array = def.get("stars", [])
	if not st.is_empty() and _pivots.has(st[0]):
		_stars = Node3D.new()
		var at: Array = st[1]
		_stars.position = Vector3(at[0], at[1], at[2])
		_stars.visible = false
		(_pivots[st[0]][0] as Node3D).add_child(_stars)
		for i in 3:
			var a := TAU * i / 3.0
			var s := _mesh_node("star", [], null)
			s.position = Vector3(cos(a), 0.0, sin(a)) * float(st[2])
			s.scale = Vector3.ONE * 4.5
			_stars.add_child(s)
			_paint.append([s, Color("#f2c84b"), false, true, {}])
	_part_count = _paint.size()
	_find_movers()
	if MERGE:
		_small_shadows_off()
		_merge_parts()
	_repaint()
	play("", 0.0)


## A part under a tenth of the whole model's size (an eye, a beak, a feather, a spot) casts no shadow: one that small is
## lost in the body's own, and each is drawn again for every shadow split - most of a model's shadow pass. Drawn and
## outlined as ever.
const SMALL_SHADOW := 0.1


func _small_shadows_off() -> void:
	var parts: Array = []  # [the part, its box in the model's own space]
	var whole := AABB()
	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var t := mi.transform
		var up := mi.get_parent()
		while up != self and up is Node3D:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		var box := t * mi.get_aabb()
		whole = box if parts.is_empty() else whole.merge(box)
		parts.append([mi, box])
	var small := whole.get_longest_axis_size() * SMALL_SHADOW
	for pb: Array in parts:
		if (pb[1] as AABB).get_longest_axis_size() < small:
			(pb[0] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Parts that never move against each other and look the same drawn as one mesh: a part goes into the nearest pivot
## at or above it that an animation moves or shows and hides (or the top of its branch, so a burst still flies apart
## as before), with the others there of its colour, pattern and shadow. Each part was three draws (its fill and two
## ink lines) and one more for every shadow split: a model of forty parts was over a hundred and fifty. Its pattern
## is the same (worked out from its size, not where it is) and so are its lines (pushed out along its own normals).
## Every model of a type comes out the same, so each mesh is made once (_merged) and shared.
var _part_count := 0
static var MERGE := true  # (tests/web_bench `no-model-merge`: every part on its own, a look at what merging changes)
static var _merged := {}  # type|anchor|look -> the merged ArrayMesh


func _merge_parts() -> void:
	var moving := {}  # (the pivots that move, or show and hide: nothing merges across them)
	for anim_name: String in def_of(type).get("anims", {}):
		for tr: Array in _tracks_of(type, anim_name):
			for p: Node3D in _pivots.get(tr[0], []):
				moving[p] = true
	for p: Node3D in _shows:
		moving[p] = true
	var groups := {}  # key -> [anchor, [paint entries]]
	var order: Array = []
	for entry: Array in _paint:
		var mi := entry[0] as MeshInstance3D
		if mi.mesh == null or mi.get_child_count() > 0 or (_stars != null and _stars.is_ancestor_of(mi)):
			continue  # (the dazed stars: shown and spun on their own)
		var anchor := mi.get_parent() as Node3D
		while anchor != _root and not moving.has(anchor) and anchor.get_parent() != _root:
			anchor = anchor.get_parent() as Node3D
		var key := "%s|%s|%s|%s|%s|%s|%s" % [type, anchor.name, (entry[1] as Color).to_html(), entry[2], entry[3], str(entry[4]),
			mi.cast_shadow]
		if not groups.has(key):
			groups[key] = [anchor, []]
			order.append(key)
		(groups[key][1] as Array).append(entry)
	for key: String in order:
		var anchor: Node3D = groups[key][0]
		var members: Array = groups[key][1]
		if members.size() < 2:
			continue
		if not _merged.has(key):
			var into := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
			for entry: Array in members:
				var mi := entry[0] as MeshInstance3D
				var t := mi.transform  # (into the anchor's space: every pivot between is at rest, and stays there)
				var up := mi.get_parent()
				while up != anchor:
					t = (up as Node3D).transform * t
					up = up.get_parent()
				for surf in mi.mesh.get_surface_count():
					MapBuilder.bake_surface(into, mi.mesh, surf, t, null)
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = into[0]
			arrays[Mesh.ARRAY_NORMAL] = into[1]
			arrays[Mesh.ARRAY_INDEX] = into[3]
			_merged[key] = MapBuilder.keep_arrays(arrays)
		var first: Array = members[0]
		var merged := MeshInstance3D.new()
		merged.name = "Merged"
		merged.mesh = _merged[key]
		merged.cast_shadow = (first[0] as MeshInstance3D).cast_shadow
		anchor.add_child(merged)
		for entry: Array in members:
			_paint.erase(entry)
			(entry[0] as MeshInstance3D).free()
		_paint.append([merged, first[1], first[2], first[3], first[4]])


## One part (and its mirror image, if it has one or its parent does).
func _add(part: Dictionary) -> void:
	var parent_name := str(part.get("parent", "root"))
	var parents: Array = _pivots.get(parent_name, [_root])
	var copies := []
	var want_mirror := bool(part.get("mirror", false))
	var side := int(part.get("side", 0))
	for k in parents.size():
		var parent: Node3D = parents[k]
		var flip: bool = _mirrored.has(parent)
		if side == 1 and flip or side == -1 and not flip and parents.size() > 1:
			continue
		copies.append(_pivot(part, parent, flip))
		if want_mirror and parents.size() == 1:
			copies.append(_pivot(part, parent, true))
	_pivots[str(part.name)] = copies


func _pivot(part: Dictionary, parent: Node3D, flip: bool) -> Node3D:
	var at: Array = part.get("at", [0, 0, 0])
	var rot: Array = part.get("rot", [0, 0, 0])
	var p := Node3D.new()
	p.name = str(part.name) + ("_m" if flip else "")
	var origin := Vector3(at[0], at[1], at[2])
	var euler := Vector3(deg_to_rad(rot[0]), deg_to_rad(rot[1]), deg_to_rad(rot[2]))
	if flip:  # (mirrored across the body: z and the turns about x and y flip, at every level of a mirrored chain)
		origin.z = -origin.z
		euler.x = -euler.x
		euler.y = -euler.y
	p.transform = Transform3D(Basis.from_euler(euler), origin)
	parent.add_child(p)
	if flip:
		_mirrored[p] = true
	_rest[p] = p.transform
	if part.has("only") or part.has("hide"):
		_shows[p] = [part.get("only", []), part.get("hide", [])]
	var mi := _mesh_node(str(part.shape), part.get("size", [1, 1, 1]), part)
	var off: Array = part.get("mesh_at", [0, 0, 0])
	mi.position += Vector3(off[0], off[1], off[2])
	p.add_child(mi)
	if bool(part.get("glass", false)):
		mi.material_override = _glass_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var lk := _look(part)
		lk["ink"] = _ink
		_paint.append([mi, Color(str(part.get("color", "#ffffff"))), bool(part.get("metal", false)), bool(part.get("glow", false)), lk])
	return p


## The mesh of a shape, sized and set in its pivot.
func _mesh_node(shape: String, size: Array, part: Variant) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var v := Vector3(float(size[0]) if size.size() > 0 else 1.0, float(size[1]) if size.size() > 1 else 1.0,
		float(size[2]) if size.size() > 2 else 1.0)
	match shape:
		"sphere":  # (a little one - an eye, a spot, a toe - from fewer triangles: at its size they look the same)
			var r := maxf(v.x, maxf(v.y, v.z))
			mi.mesh = _shared("sphere" if r > 6.0 else ("sphere_s" if r > 2.5 else "sphere_xs"))
			mi.scale = v
		"box":
			mi.mesh = _shared("box" if maxf(v.x, maxf(v.y, v.z)) > 6.0 else "box_s")
			mi.scale = v
		"cyl":
			mi.mesh = _shared("cyl")
			mi.scale = v
		"cone", "gem":
			mi.mesh = _shared(shape)
			mi.scale = v
			mi.position = Vector3(0.0, v.y * 0.5, 0.0)
		"limb":
			var key := "limb:%s:%s:%s" % [size[0], size[1], size[2]]
			if not _meshes.has(key):
				_meshes[key] = RigModel._capsule(float(size[0]), float(size[1]), float(size[2]))
			mi.mesh = _meshes[key]
			mi.basis = Basis(Vector3.RIGHT, PI)  # (hanging down from its joint)
		"ring":
			var key := "ring:%s:%s" % [size[0], size[1]]
			if not _meshes.has(key):
				var t := TorusMesh.new()
				t.inner_radius = float(size[0]) - float(size[1])
				t.outer_radius = float(size[0]) + float(size[1])
				t.rings = 32
				t.ring_segments = 8
				_meshes[key] = t
			mi.mesh = _meshes[key]
			mi.scale = Vector3(1.0, 1.0, float(size[2]) / maxf(float(size[0]), 0.01))
		"prism":
			var pts := PackedVector2Array()
			for q: Array in (part as Dictionary).points:
				pts.append(Vector2(q[0], q[1]))
			var key := "prism:%s:%s" % [str(pts), size[0]]
			if not _meshes.has(key):
				_meshes[key] = _prism(pts, float(size[0]))
			mi.mesh = _meshes[key]
		"cape":
			var key := "cape:%s:%s" % [size[0], size[1]]
			if not _meshes.has(key):
				_meshes[key] = RigModel._cape_mesh(float(size[0]), float(size[1]))
			mi.mesh = _meshes[key]
		"star":
			if not _meshes.has("star"):
				var pts := PackedVector2Array()
				for i in 10:
					var a := PI * 0.5 + TAU * i / 10.0
					pts.append(Vector2(cos(a), sin(a)) * (1.0 if i % 2 == 0 else 0.45))
				_meshes["star"] = _prism(pts, 0.4)
			mi.mesh = _meshes["star"]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _shared(kind: String) -> Mesh:
	if not _meshes.has(kind):
		match kind:
			"sphere":
				var s := SphereMesh.new()
				s.radius = 1.0
				s.height = 2.0
				s.radial_segments = 32
				s.rings = 16
				_meshes[kind] = s
			"sphere_s", "sphere_xs":
				var s := SphereMesh.new()
				s.radius = 1.0
				s.height = 2.0
				s.radial_segments = 20 if kind == "sphere_s" else 14
				s.rings = 10 if kind == "sphere_s" else 7
				_meshes[kind] = s
			"box":
				_meshes[kind] = _rounded_box(14, 24)
			"box_s":
				_meshes[kind] = _rounded_box(8, 16)
			"cyl":
				var c := CylinderMesh.new()
				c.top_radius = 1.0
				c.bottom_radius = 1.0
				c.height = 1.0
				c.radial_segments = 28
				_meshes[kind] = c
			"cone":
				var c := CylinderMesh.new()
				c.top_radius = 0.0
				c.bottom_radius = 1.0
				c.height = 1.0
				c.radial_segments = 14
				_meshes[kind] = c
			"gem":  # (six flat facets)
				var c := CylinderMesh.new()
				c.top_radius = 0.0
				c.bottom_radius = 1.0
				c.height = 1.0
				c.radial_segments = 6
				c.rings = 1
				_meshes[kind] = c
	return _meshes[kind]


## A box with well rounded edges and corners (a superellipsoid, 1 across): nothing on a boss is a hard block.
static func _rounded_box(RINGS: int, SEGS: int) -> ArrayMesh:
	const E := 0.3
	var pw := func(v: float) -> float: return signf(v) * pow(absf(v), E)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RINGS + 1:
		var th := lerpf(-PI * 0.5, PI * 0.5, float(i) / RINGS)
		for j in SEGS + 1:
			var ph := TAU * j / SEGS
			var x: float = pw.call(cos(th)) * pw.call(cos(ph))
			var z: float = pw.call(cos(th)) * pw.call(sin(ph))
			st.add_vertex(Vector3(x, pw.call(sin(th)), z) * 0.5)
	for i in RINGS:
		for j in SEGS:
			var v := i * (SEGS + 1) + j
			var w := v + SEGS + 1
			st.add_index(v)
			st.add_index(w)
			st.add_index(v + 1)
			st.add_index(v + 1)
			st.add_index(w)
			st.add_index(w + 1)
	st.generate_normals()
	return MapBuilder.keep_arrays(st.commit_to_arrays())


## A flat shape (points in the x-y plane) given `depth` along z, with flat sides.
static func _prism(pts: PackedVector2Array, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz := depth * 0.5
	var tris := Geometry2D.triangulate_polygon(pts)
	for side: float in [1.0, -1.0]:
		var n := Vector3(0.0, 0.0, side)
		for k in range(0, tris.size(), 3):
			_tri(st, Vector3(pts[tris[k]].x, pts[tris[k]].y, hz * side), Vector3(pts[tris[k + 1]].x, pts[tris[k + 1]].y, hz * side),
				Vector3(pts[tris[k + 2]].x, pts[tris[k + 2]].y, hz * side), n)
	var ccw := not Geometry2D.is_polygon_clockwise(pts)
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var e := b - a
		var out := Vector3(e.y, -e.x, 0.0) if ccw else Vector3(-e.y, e.x, 0.0)
		out = out.normalized()
		var a0 := Vector3(a.x, a.y, hz)
		var a1 := Vector3(a.x, a.y, -hz)
		var b0 := Vector3(b.x, b.y, hz)
		var b1 := Vector3(b.x, b.y, -hz)
		_tri(st, a0, b0, b1, out)
		_tri(st, a0, b1, a1, out)
	return MapBuilder.keep_arrays(st.commit_to_arrays())


## One triangle facing `n` (Godot's front faces wind clockwise).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)


## A part's material in a tone: the figures' toon shading (RigModel.GEAR_SHADER), a thin ink line hugging it
## and a thicker one pushed back (only round the silhouette), as the ink sprites' inner and outer lines.
static func material(c: Color, metal: bool, glow: bool, tone: Tone, look := {}) -> ShaderMaterial:
	var acc: Color = look.get("accent", c.lerp(SHADOW_TONE, 0.5).darkened(0.15))
	var ink := float(look.get("ink", 1.0))
	var key := [c.to_rgba32(), metal, glow, tone, acc.to_rgba32(), int(look.get("pattern", 0)), float(look.get("cell", 8.0)),
		float(look.get("amount", 0.55)), ink, bool(look.get("fade", false)), int(look.get("coat", 0))]
	if _materials.has(key):
		return _materials[key]
	if _fill == null:
		_fill = Shader.new()
		_fill.code = BOSS_SHADER
	var col := c
	if tone == Tone.PALE and not glow:
		col = c.lerp(Color(0.94, 0.91, 0.96), 0.72)
		acc = acc.lerp(Color(0.8, 0.76, 0.86), 0.72)
	elif tone == Tone.RED and not glow:
		col = c.lerp(Color(1.0, 0.32, 0.32), 0.45)
		acc = acc.lerp(Color(0.7, 0.15, 0.15), 0.45)
	var m := ShaderMaterial.new()
	m.shader = _fill
	m.set_shader_parameter(&"tint", Vector3(col.r, col.g, col.b))
	m.set_shader_parameter(&"accent", Vector3(acc.r, acc.g, acc.b))
	m.set_shader_parameter(&"pattern", int(look.get("pattern", 0)))
	m.set_shader_parameter(&"cell", float(look.get("cell", 8.0)))
	m.set_shader_parameter(&"amount", float(look.get("amount", 0.55)))
	m.set_shader_parameter(&"metal", 1.0 if metal and tone == Tone.NORMAL else 0.0)
	m.set_shader_parameter(&"glow", 1.0 if glow else 0.0)
	if look.has("coat"):
		m.set_shader_parameter(&"coat", float(look.coat))
	var inner := _hull_material(INNER_INK, ink)
	var outer := _hull_material(OUTER_INK, ink)
	outer.set_shader_parameter(&"bottom", OUTER_BOTTOM)
	m.next_pass = inner
	inner.next_pass = outer
	_materials[key] = m
	if look.get("fade", false):
		_fading.append_array([m, inner, outer])
		for f: ShaderMaterial in [m, inner, outer]:
			f.set_shader_parameter(&"far_fade", fade_far)
			f.set_shader_parameter(&"fade_band", Styles.FADE_BAND)
	return m


## (the models that turn into their billboards far off: the distance it happens at, kept up to date - Performance
## mode moves it nearer)
static var fade_far := 34.0
static var _fading: Array[ShaderMaterial] = []


static func set_fade_far(far: float) -> void:
	if far == fade_far or is_inf(far):
		return
	fade_far = far
	for f in _fading:
		f.set_shader_parameter(&"far_fade", far)


## How far through its swap to its billboard this model is (Styles.model_blend: 0 whole, 1 the sprite alone), for its
## dissolve, going by the nearest player, in step with its sprite's fade. A plain uniform, not an instance one: a browser's
## WebGL only has room for a few thousand of those, and a map full of models ran out (garbage swaps: dark flickering
## dissolves). So a model shares its look's materials while it's whole, and has copies of its own (the same shaders,
## nothing new to build) only while it's part way through.
var _swap := 0.0
var _own := {}  # MeshInstance3D -> [fill, inner, outer] copies, while it swaps


func set_swap(k: float) -> void:
	if is_equal_approx(k, _swap):
		return
	var was := _swap
	_swap = k
	if k <= 0.0 or was <= 0.0:
		_repaint()
	if k > 0.0:
		for chain: Array in _own.values():
			for f: ShaderMaterial in chain:
				f.set_shader_parameter(&"swap_k", k)


func _own_copy(mi: MeshInstance3D, shared: ShaderMaterial) -> ShaderMaterial:
	var m := shared.duplicate() as ShaderMaterial
	var inner := (shared.next_pass as ShaderMaterial).duplicate() as ShaderMaterial
	var outer := (shared.next_pass.next_pass as ShaderMaterial).duplicate() as ShaderMaterial
	m.next_pass = inner
	inner.next_pass = outer
	for f: ShaderMaterial in [m, inner, outer]:
		f.set_shader_parameter(&"far_fade", fade_far)
		f.set_shader_parameter(&"swap_k", _swap)
	_own[mi] = [m, inner, outer]
	return m


## This model dissolves into its billboard far off (and back as you come near): MapEnemies, MapProps, the
## followers. The rest (a boss, a mount, a portrait) never do.
func fade_with_distance() -> void:
	for entry: Array in _paint:
		var lk: Dictionary = (entry[4] as Dictionary).duplicate()
		lk["fade"] = true
		entry[4] = lk
	_repaint()


## A grown-up pet's coat (PetGrowth.Stage): its body in gold, a rainbow moving through it, crystal, a starry sky, or
## heavenly white; the things it wears keep their own colours, livelier (PetGrowth.coated). And what goes round it: PetAura.
var _coat := 0
var _aura: Node3D


func set_coat(stage: int) -> void:
	if stage == _coat:
		return
	_coat = stage
	_repaint()
	if _aura != null:
		_aura.queue_free()
	_aura = PetAura.solid(stage)
	if _aura != null:
		_root.add_child(_aura)


## Turned right round where it stands (`spin`), and head over heels round its middle (`tumble`), after this frame's pose.
func turn_about(spin: float, tumble: float) -> void:
	var mid := Vector3(0, (stars_at if stars_at > 0.0 else 26.0) * 0.5, 0)
	var turn := Basis(Vector3.UP, spin) * Basis(Vector3.BACK, tumble)
	_root.transform = Transform3D(turn, mid - turn * mid) * _root.transform


static func _hull_material(row: Array, ink := 1.0) -> ShaderMaterial:
	if _hull == null:
		_hull = Shader.new()
		_hull.code = HULL_SHADER
	var h := ShaderMaterial.new()
	h.shader = _hull
	h.set_shader_parameter(&"color", OUTLINE.srgb_to_linear())  # (the uniform's raw: linear, so it shows as #1f1420 itself)
	h.set_shader_parameter(&"world_width", float(row[0]) * UNIT * ink)
	h.set_shader_parameter(&"min_px", float(row[1]) * minf(ink * 1.25, 1.0))
	h.set_shader_parameter(&"max_px", maxf(float(row[2]) * ink, float(row[1])))
	h.set_shader_parameter(&"push", float(row[3]) * UNIT * ink)
	return h


static func _glass_material() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color(0.62, 0.91, 0.78, 0.38)
		_glass.rim_enabled = false
	return _glass


func _repaint() -> void:
	_own.clear()
	for entry: Array in _paint:
		if not is_instance_valid(entry[0]):
			continue  # (a part that's gone: the rest still repaint)
		var mi := entry[0] as MeshInstance3D
		if mi == _skin:
			mi.mesh = _skin_mesh()
			var one := _skin_material(_ink, _tone, bool((entry[4] as Dictionary).get("fade", false)))
			mi.material_override = _own_copy(mi, one) if _swap > 0.0 and bool((entry[4] as Dictionary).get("fade", false)) else one
			continue
		var as_it_is := _in_coat(entry)
		var shared := material(as_it_is[0], as_it_is[1], entry[3], _tone, as_it_is[2])
		var fades := bool((entry[4] as Dictionary).get("fade", false)) and shared.next_pass != null
		mi.material_override = _own_copy(mi, shared) if fades and _swap > 0.0 else shared


## A part's colour, whether it's metal, and its look, in the coat it's wearing.
func _in_coat(entry: Array) -> Array:
	var c: Color = entry[1]
	var look: Dictionary = entry[4]
	var metal: bool = entry[2]
	if _coat >= PetGrowth.Stage.GOLDEN and not entry[3] and PetGrowth.coated(c, type):
		look = look.duplicate()
		if _coat >= PetGrowth.Stage.RAINBOW:
			look.coat = PetGrowth.coat_kind(_coat)
		else:  # (its own patterns, in a darker gold)
			c = PetGrowth.gold(c)
			look.accent = PetGrowth.gold(look.accent).lerp(Color("#a8580e"), 0.6)
			metal = true
	elif _coat >= PetGrowth.Stage.GOLDEN and not entry[3] and c.get_luminance() > 0.2:
		c = PetGrowth.livelier(c)
	return [c, metal, look]


## ---- one mesh ----
## A model that's out in the world moving about (a pet, an enemy, a mount) drawn as one mesh with a joint for each
## part that moves, its colours and patterns kept in the mesh: its eleven or so pieces were three draws each (the fill and
## two ink lines) in every view, and one more each for every shadow split. Posed just as before (the same pivots); each
## frame their places go to the mesh's joints. Parts shown only now and then, glass ones and the dazed stars stay
## apart. Not for models whose pieces something else repaints or takes (props, chests, icons).
var _skin: MeshInstance3D
var _skel := RID()
var _movers: Array[Node3D] = []       # the top, and every pivot an animation moves
var _bones: Array[Node3D] = []        # each joint's pivot, parents first
var _bone_up := PackedInt32Array()    # ...the joint above it (-1 none)
var _bone_off: Array = []             # ...from that one to it, past the still pivots between (null: nothing between)
var _bone_moves := PackedByteArray()
var _bone_at: Array[Transform3D] = []
var _skin_paint: Array = []           # [vertices, the part's own paint entry]
static var ONE_MESH := true           # (tests: off, a look at what it changes)
static var _skin_shapes := {}         # type -> [vertices, normals, pattern places, joints, indices]
static var _skin_meshes := {}         # type|coat -> its mesh
static var _skin_fill: Shader
static var _skin_hull: Shader
static var _skin_mats := {}


func _find_movers() -> void:
	_movers = [_root]
	var seen := {_root: true}
	for anim_name: String in def_of(type).get("anims", {}):
		for tr: Array in _tracks_of(type, anim_name):
			for p: Node3D in _pivots.get(tr[0], []):
				if not seen.has(p):
					seen[p] = true
					_movers.append(p)


func one_mesh() -> void:
	if _skin != null or not MERGE or not ONE_MESH:
		return
	var moving := {}
	for p in _movers:
		moving[p] = true
	var at_bone := {}
	var took: Array = []
	var shape: Array = _skin_shapes.get(type, [])
	var build := shape.is_empty()
	var into := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	var places := PackedVector3Array()
	var joints := PackedInt32Array()
	for entry: Array in _paint:
		var mi := entry[0] as MeshInstance3D
		if mi.mesh == null or mi.get_child_count() > 0 or (_stars != null and _stars.is_ancestor_of(mi)):
			continue
		var now_and_then := false
		var up := mi.get_parent()
		while up != self:
			now_and_then = now_and_then or _shows.has(up)
			up = up.get_parent()
		if now_and_then:
			continue
		var t := mi.transform
		var bone := mi.get_parent() as Node3D
		while bone != _root and not moving.has(bone) and bone.get_parent() != _root:
			t = bone.transform * t  # (still between here and the joint: at rest, as it stays)
			bone = bone.get_parent() as Node3D
		var b := _bone_of(bone, moving, at_bone)
		var n := 0
		if build:
			var had := (into[0] as PackedVector3Array).size()
			var size := mi.transform.basis.get_scale().abs()
			for surf in mi.mesh.get_surface_count():
				MapBuilder.bake_surface(into, mi.mesh, surf, t, null)
				places.append_array(Transform3D(Basis.from_scale(size), Vector3.ZERO) * (MapBuilder._arrays_of(mi.mesh, surf)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			n = (into[0] as PackedVector3Array).size() - had
			var js := PackedInt32Array()
			js.resize(n * 4)
			js.fill(b)
			joints.append_array(js)
		_skin_paint.append([n, entry])
		took.append(entry)
	if took.size() < 2:
		_skin_paint.clear()
		_bones.clear()
		return
	if build:
		shape = [into[0], into[1], places, joints, into[3], _skin_paint.map(func(s: Array) -> int: return s[0])]
		_skin_shapes[type] = shape
	else:
		for i in _skin_paint.size():
			_skin_paint[i][0] = shape[5][i]
	_bone_at.resize(_bones.size())
	_skel = RenderingServer.skeleton_create()
	RenderingServer.skeleton_allocate_data(_skel, _bones.size())
	_skin = MeshInstance3D.new()
	_skin.name = "Skin"
	var fade := bool((took[0][4] as Dictionary).get("fade", false))
	for entry: Array in took:
		_paint.erase(entry)
		(entry[0] as MeshInstance3D).free()
		entry[0] = null
	_paint.push_front([_skin, Color.WHITE, false, false, {"fade": fade}])
	_skin.tree_entered.connect(_join_bones)
	_root.add_child(_skin)
	_repaint()
	_join_bones()
	_set_bones(true)
	for c in _root.get_children():  # (joints with nothing of their own to draw: out of the scene, only sums from here on)
		if c != _skin and c is Node3D and c.find_children("*", "VisualInstance3D", true, false).is_empty() \
				and (_stars == null or not c.is_ancestor_of(_stars)):
			_root.remove_child(c)
			_off_scene.append(c)


var _off_scene: Array[Node] = []


func _join_bones() -> void:
	RenderingServer.instance_attach_skeleton(_skin.get_instance(), _skel)


func _bone_of(p: Node3D, moving: Dictionary, at_bone: Dictionary) -> int:
	if at_bone.has(p):
		return at_bone[p]
	var up := -1
	var off := Transform3D.IDENTITY
	if p != _root:
		var q := p.get_parent() as Node3D
		while q != _root and not moving.has(q):
			off = q.transform * off
			q = q.get_parent() as Node3D
		up = _bone_of(q, moving, at_bone) if q != _root else -1
	at_bone[p] = _bones.size()
	_bones.append(p)
	_bone_up.append(up)
	_bone_off.append(null if off == Transform3D.IDENTITY else off)
	_bone_moves.append(1 if p != _root and moving.has(p) else 0)
	return at_bone[p]


## The pivots' places to the mesh's joints (within the top, which moves the mesh itself). `all`: the still ones too.
func _set_bones(all: bool) -> void:
	for i in _bones.size():
		if not all and _bone_moves[i] == 0:
			continue
		var t := _bones[i].transform if _bones[i] != _root else Transform3D.IDENTITY
		if _bone_off[i] != null:
			t = (_bone_off[i] as Transform3D) * t
		if _bone_up[i] >= 0:
			t = _bone_at[_bone_up[i]] * t
		_bone_at[i] = t
		RenderingServer.skeleton_bone_set_transform(_skel, i, t)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _skel.is_valid():
		RenderingServer.free_rid(_skel)
		_skel = RID()
		for c in _off_scene:
			c.free()
		_off_scene.clear()


## The one mesh in the coat it's wearing (each made once, and shared by every model of the type).
func _skin_mesh() -> ArrayMesh:
	var key := "%s|%d" % [type, _coat if _coat >= PetGrowth.Stage.GOLDEN else 0]
	if _skin_meshes.has(key):
		return _skin_meshes[key]
	var shape: Array = _skin_shapes[type]
	var total := (shape[0] as PackedVector3Array).size()
	var tints := PackedColorArray()
	var accents := PackedVector3Array()
	var looks := PackedVector4Array()
	for s: Array in _skin_paint:
		var e: Array = s[1]
		var w := _in_coat(e)
		var c: Color = w[0]
		var look: Dictionary = w[2]
		var acc: Color = look.get("accent", c.lerp(SHADOW_TONE, 0.5).darkened(0.15))
		var a := PackedColorArray()
		a.resize(s[0])
		a.fill(Color(c.r, c.g, c.b, 1.0 if e[3] else 0.0))
		tints.append_array(a)
		var b := PackedVector3Array()
		b.resize(s[0])
		b.fill(Vector3(acc.r, acc.g, acc.b))
		accents.append_array(b)
		var l := PackedVector4Array()
		l.resize(s[0])
		l.fill(Vector4(int(look.get("pattern", 0)) + (8 if w[1] else 0), float(look.get("cell", 8.0)), float(look.get("amount", 0.55)), float(look.get("coat", 0.0))))
		looks.append_array(l)
	var weights := PackedVector4Array()
	weights.resize(total)
	weights.fill(Vector4(1, 0, 0, 0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = shape[0]
	arrays[Mesh.ARRAY_NORMAL] = shape[1]
	arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_CUSTOM0] = accents.to_byte_array().to_float32_array()  # (a browser misreads the packed-byte kind)
	arrays[Mesh.ARRAY_CUSTOM1] = (shape[2] as PackedVector3Array).to_byte_array().to_float32_array()
	arrays[Mesh.ARRAY_CUSTOM2] = looks.to_byte_array().to_float32_array()
	arrays[Mesh.ARRAY_BONES] = shape[3]
	arrays[Mesh.ARRAY_WEIGHTS] = weights.to_byte_array().to_float32_array()
	arrays[Mesh.ARRAY_INDEX] = shape[4]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		| (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT))
	_skin_meshes[key] = mesh
	return mesh


## material()'s, for a whole model's one mesh: the same shading, each part's colours and pattern read from the mesh.
static func _skin_material(ink: float, tone: Tone, fade: bool) -> ShaderMaterial:
	var key := [ink, tone, fade]
	if _skin_mats.has(key):
		return _skin_mats[key]
	if _skin_fill == null:
		var code := BOSS_SHADER
		for u: String in ["uniform vec3 tint = vec3(1.0);", "uniform vec3 accent = vec3(0.4);", "uniform float metal = 0.0;", "uniform float glow = 0.0;",
				"uniform int pattern = 0;", "uniform float cell = 10.0;", "uniform float amount = 0.5;", "uniform float coat = 0.0;"]:
			assert(u in code)
			var bits := u.split(" ")
			code = code.replace(u, "varying flat %s %s;" % [bits[1], bits[2]])
		code = code.replace("v_pos = VERTEX * s / 0.02;", SKIN_VERTEX)
		code = code.replace("varying vec3 v_pos;", "varying vec3 v_pos;\nuniform int tone = 0;")
		_skin_fill = Shader.new()
		_skin_fill.code = code
		_skin_hull = Shader.new()
		_skin_hull.code = HULL_SHADER.replace("v_pos = VERTEX * s / 0.02;", "v_pos = CUSTOM1.xyz * s / 0.02;")
	var m := ShaderMaterial.new()
	m.shader = _skin_fill
	m.set_shader_parameter(&"tone", 1 if tone == Tone.PALE else (2 if tone == Tone.RED else 0))
	var inner := _hull_material(INNER_INK, ink)
	var outer := _hull_material(OUTER_INK, ink)
	inner.shader = _skin_hull
	outer.shader = _skin_hull
	outer.set_shader_parameter(&"bottom", OUTER_BOTTOM)
	m.next_pass = inner
	inner.next_pass = outer
	_skin_mats[key] = m
	if fade:
		_fading.append_array([m, inner, outer])
		for f: ShaderMaterial in [m, inner, outer]:
			f.set_shader_parameter(&"far_fade", fade_far)
			f.set_shader_parameter(&"fade_band", Styles.FADE_BAND)
	return m


## (what material() works out for a tone, per part)
const SKIN_VERTEX := """v_pos = CUSTOM1.xyz * s / 0.02;
	tint = COLOR.rgb;
	accent = CUSTOM0.rgb;
	metal = step(7.5, CUSTOM2.x);
	glow = COLOR.a;
	pattern = int(CUSTOM2.x - 8.0 * metal + 0.5);
	cell = CUSTOM2.y;
	amount = CUSTOM2.z;
	coat = CUSTOM2.w;
	if (tone > 0) {
		metal = 0.0;
		if (glow < 0.5) {
			tint = tone == 1 ? mix(tint, vec3(0.94, 0.91, 0.96), 0.72) : mix(tint, vec3(1.0, 0.32, 0.32), 0.45);
			accent = tone == 1 ? mix(accent, vec3(0.8, 0.76, 0.86), 0.72) : mix(accent, vec3(0.7, 0.15, 0.15), 0.45);
		}
	}"""


## A part's second colour and pattern (MODELS' "accent", "pattern", "cell", "amount").
static func _look(part: Dictionary) -> Dictionary:
	var c := Color(str(part.get("color", "#ffffff")))
	return {"accent": Color(str(part.accent)) if part.has("accent") else c.lerp(SHADOW_TONE, 0.5).darkened(0.15),
		"pattern": int(PATTERNS.get(str(part.get("pattern", "grain")), 0)), "cell": float(part.get("cell", 8.0)),
		"amount": float(part.get("amount", 0.55))}


## Hurt (the pale flash its sprite has), a power-up chip (red), or itself.
func set_tone(t: Tone) -> void:
	if t != _tone:
		_tone = t
		_repaint()


## Plays its sprite's animation `name` (a new one starts from its beginning), `dt` on. `u`: how far through
## its loop the sprite is (0..1; -1 when the sprite's animation doesn't loop), `period`: how long that loop takes.
func play(anim_name: String, dt: float, u := -1.0, period := 0.0) -> void:
	if _dying:
		return  # (its death plays by itself: _process)
	if anim_name != anim:
		if anim != "":
			_from.clear()
			for p: Node3D in _movers:
				_from[p] = p.transform
			_blend_t = 0.0
		anim = anim_name
		anim_t = 0.0
	else:
		anim_t += dt
	_blend_t += dt
	sync_u = u
	sync_period = period
	if unseen and anim_t > 0.0:  # (out of everyone's view: its clock runs on, so it's right when it's seen again)
		return
	_pose()


var unseen := false  # in none of this machine's views (MapSplit.unseen): not posed again till it is, or plays something new


const TK_WAVE := 0
const TK_RISE := 1
const TK_SPIN := 2
const _CHANNELS := {"rx": 0, "ry": 1, "rz": 2, "px": 3, "py": 4, "pz": 5, "s": 6, "sx": 7, "sy": 8, "sz": 9}
static var _compiled := {}  # model key -> {anim -> its tracks as [part, channel, base, amp, rate, phase, flip phase, kind, side]}


## A model's animation's tracks, read once into plain numbers (the defs' strings and optional fields looked at once,
## not every frame by every model on screen).
static func _tracks_of(key: String, anim_name: String) -> Array:
	var per: Dictionary = _compiled.get(key, {})
	if per.has(anim_name):
		return per[anim_name]
	var anims: Dictionary = def_of(key).get("anims", {})
	var raw: Array = anims.get(anim_name, anims.values()[0] if not anims.is_empty() else [])
	var out: Array = []
	for tr: Array in raw:
		var kind := str(tr[7]) if tr.size() > 7 else "s"
		out.append([str(tr[0]), int(_CHANNELS.get(str(tr[1]), -1)), float(tr[2]), float(tr[3]), float(tr[4]), float(tr[5]),
			float(tr[6]) if tr.size() > 6 else 0.0, TK_RISE if kind == "r" else (TK_SPIN if kind == "spin" else TK_WAVE),
			int(tr[8]) if tr.size() > 8 else 0])
	per[anim_name] = out
	_compiled[key] = per
	return out


func _pose() -> void:
	for p: Node3D in _movers:  # (the rest never leave their places)
		p.transform = _rest[p]
	var tracks := _tracks_of(type, anim)
	var turn := {}   # Node3D -> Vector3 (degrees)
	var move := {}   # Node3D -> Vector3
	var grow := {}   # Node3D -> Vector3
	var synced := sync_u >= 0.0 and sync_period > 0.0
	for tr: Array in tracks:
		var side: int = tr[8]
		for p: Node3D in _pivots.get(tr[0], []):
			var flip: bool = _mirrored.has(p)
			if side != 0 and (side == 1) == flip:
				continue  # (one side only)
			var phase: float = tr[5] + (tr[6] if flip else 0.0)
			var base: float = tr[2]
			var amp: float = tr[3]
			var rate: float = tr[4]
			var v: float
			match tr[7]:
				TK_RISE:
					var k := clampf(anim_t * rate, 0.0, 1.0)
					v = base + amp * k * k * (3.0 - 2.0 * k)
				TK_SPIN:
					v = base + anim_t * rate * 360.0
				_:
					if synced:  # (whole cycles to the sprite's loop: on its beat)
						var cycles := maxf(1.0, roundf(rate * sync_period))
						v = base + amp * sin(TAU * (sync_u * cycles + phase))
					else:
						v = base + amp * sin(TAU * (anim_t * rate + phase))
			var ch: int = tr[1]
			if ch < 3:  # rx, ry, rz
				if ch < 0:
					continue
				var r: Vector3 = turn.get(p, Vector3.ZERO)
				r[ch] += -v if flip and ch < 2 else v
				turn[p] = r
			elif ch < 6:  # px, py, pz
				var m: Vector3 = move.get(p, Vector3.ZERO)
				m[ch - 3] += -v if flip and ch == 5 else v
				move[p] = m
			else:  # s, sx, sy, sz
				var g: Vector3 = grow.get(p, Vector3.ZERO)
				if ch == 6:
					g += Vector3.ONE * v
				else:
					g[ch - 7] += v
				grow[p] = g
	for p: Node3D in turn:
		var r: Vector3 = turn[p]
		p.basis = (_rest[p] as Transform3D).basis * Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)))
	for p: Node3D in move:
		p.position = (_rest[p] as Transform3D).origin + (move[p] as Vector3)
	for p: Node3D in grow:
		p.scale = Vector3.ONE + (grow[p] as Vector3)
	if _blend_t < BLEND:  # (crossfading in from the last animation's pose)
		var k := _blend_t / BLEND
		k = k * k * (3.0 - 2.0 * k)
		for p: Node3D in _from:
			if is_instance_valid(p):
				p.transform = (_from[p] as Transform3D).interpolate_with(p.transform, k)
	for p: Node3D in _shows:
		var s: Array = _shows[p]
		p.visible = ((s[0] as Array).is_empty() or (s[0] as Array).has(anim)) and not (s[1] as Array).has(anim)
	if (dazed or anim == "dazed") and _stars == null and stars_at > 0.0:
		_make_stars(_root, Vector3(0, stars_at, 0), 10.0)
	if _stars != null:
		_stars.visible = anim == "dazed" or dazed
		_stars.rotation.y = anim_t * 4.0 + _punch
	# a pulse of squash and stretch (presentation)
	if _punch > 0.0:
		_punch = maxf(_punch - 1.0 / 60.0, 0.0)
		var k := sin(_punch / 0.22 * PI) * 0.18
		_root.scale *= Vector3(1.0 + k, 1.0 - k, 1.0 + k)
	if _skin != null:
		_set_bones(false)



## A squash-stretch pulse: a hit, a landing.
func punch(strength := 0.22) -> void:
	_punch = maxf(_punch, strength)


## Beaten (presentation; it plays by itself from here, and frees itself when it's done):
##   a stomp ....... squashed flat with a wobble, then it sinks into the ground;
##   anything else . knocked tumbling away (`away`, flat in the world), then it bursts apart: every part
##                   flies off spinning, bounces once and shrinks away, with a puff and a few stars.
func die(flat: bool, away := Vector3.ZERO) -> void:
	if _dying:
		return
	_dying = true
	_flat = flat
	_death = 0.0
	_away = Vector3(away.x, 0.0, away.z).normalized() if Vector2(away.x, away.z).length() > 0.01 else Vector3.ZERO
	_root_rest = _root.transform
	set_process(true)


var _away := Vector3.ZERO
var _root_rest := Transform3D()
var _bits: Array = []          # [part, velocity (model px / s), spin, floor y] once it bursts
var _burst := false
var _fx_rng := RandomNumberGenerator.new()
const DEATH_FLAT := 0.9        # how long a squashed one lasts...
const DEATH_KNOCK := 1.15      # ...and a knocked one (its tumble, then the pieces)
const KNOCK_TUMBLE := 0.32


func _process(delta: float) -> void:
	if not _dying:
		set_process(false)
		return
	_death += delta
	if _flat:
		var k := minf(_death / 0.16, 1.0)
		var wob := sin(_death * 34.0) * 0.12 * maxf(1.0 - _death / 0.5, 0.0)
		var sy := maxf(1.0 - 0.86 * k + wob, 0.1)
		var sx := 1.0 + 0.55 * k - wob * 0.6
		_root.transform = Transform3D(_root_rest.basis.scaled(Vector3(sx, sy, sx)), _root_rest.origin)
		if _death > 0.45:  # into the ground
			_root.position.y -= (_death - 0.45) * stars_at * 1.6
		if _death >= DEATH_FLAT:
			queue_free()
		return
	if _death < KNOCK_TUMBLE:  # knocked away, tumbling end over end
		var push := global_transform.basis.inverse() * (_away * 3.2 + Vector3.UP * 1.4) * delta
		_root.position += push
		_root.rotate_object_local(Vector3.RIGHT, delta * 14.0)
		_root.rotate_object_local(Vector3.FORWARD, delta * 6.0)
		return
	if not _burst:
		_burst = true
		Vfx.spawn("star_poof", global_position + Vector3.UP * stars_at * base_scale * 0.5, -1, {"scale": 1.2})
		Vfx.spawn("smoke_ring", global_position + Vector3.UP * stars_at * base_scale * 0.4)
		_fx_rng.seed = get_instance_id()
		var mid := Vector3(0, stars_at * 0.5, 0)
		for c in _root.get_children() + _off_scene:
			if not c is Node3D or c == _skin:
				continue
			var n := c as Node3D
			var out := n.position - mid
			out = out.normalized() if out.length() > 0.01 else Vector3(_fx_rng.randf_range(-1, 1), 0.5, _fx_rng.randf_range(-1, 1)).normalized()
			var vel := (out * _fx_rng.randf_range(70.0, 140.0) + Vector3.UP * _fx_rng.randf_range(90.0, 170.0))
			var spin := Vector3(_fx_rng.randf_range(-9, 9), _fx_rng.randf_range(-9, 9), _fx_rng.randf_range(-9, 9))
			_bits.append([n, vel, spin, -stars_at * 0.6])
	var t := _death - KNOCK_TUMBLE
	for b: Array in _bits:
		var n: Node3D = b[0]
		if not is_instance_valid(n):
			continue
		var vel: Vector3 = b[1]
		vel.y -= 520.0 * delta
		n.position += vel * delta
		if n.position.y < b[3] and vel.y < 0.0:  # one bounce off the ground
			vel.y = -vel.y * 0.35
			vel.x *= 0.6
			vel.z *= 0.6
		b[1] = vel
		n.rotation += (b[2] as Vector3) * delta
		if t > 0.45:
			n.scale *= maxf(1.0 - delta * 5.0, 0.0)
	if _skin != null:
		_set_bones(true)
	if _death >= DEATH_KNOCK:
		queue_free()


## Three stars circling at `at` (radius `r`, model px), shown while dazed.
func _make_stars(parent: Node3D, at: Vector3, r: float) -> void:
	_stars = Node3D.new()
	_stars.position = at
	_stars.visible = false
	parent.add_child(_stars)
	for i in 3:
		var a := TAU * i / 3.0
		var s := _mesh_node("star", [], null)
		s.position = Vector3(cos(a), 0.0, sin(a)) * r
		s.scale = Vector3.ONE * 4.5
		_stars.add_child(s)
		_paint.append([s, Color("#f2c84b"), false, true, {}])
		s.material_override = material(Color("#f2c84b"), false, true, _tone, {})


## Faces `dir` (flat, in the world), turning there smoothly.
func face(dir: Vector3, dt: float) -> void:
	if Vector2(dir.x, dir.z).length_squared() < 1e-6:
		return
	var want := atan2(-dir.z, dir.x)
	if absf(angle_difference(_yaw, want)) < 0.0005:
		return  # (facing it already)
	_yaw = lerp_angle(_yaw, want, 1.0 - exp(-12.0 * dt))
	rotation.y = _yaw


## Faces `dir` at once (a new model).
func face_now(dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length_squared() > 1e-6:
		_yaw = atan2(-dir.z, dir.x)
		rotation.y = _yaw


static var _footprints := {}


## A model's footprint in its own pixels: [half length (along +x), half width (across)], from its parts' places
## and sizes alone - no turns, no trigonometry, so it comes out the same on every machine (MapEnemies sizes an
## enemy's body by it, which is simulation). Parts only shown sometimes, flat fins and wings, and capes don't count.
static func footprint(key: String) -> Vector2:
	if _footprints.has(key):
		return _footprints[key]
	var d := def_of(key)
	var at := {"root": Vector3.ZERO}
	var lx := 0.0
	var lz := 0.0
	for part: Dictionary in d.get("parts", []):
		var parent := str(part.get("parent", "root"))
		if part.has("only") or not at.has(parent):
			continue
		var a: Array = part.get("at", [0, 0, 0])
		var o: Vector3 = at[parent] + Vector3(float(a[0]), float(a[1]), float(a[2]))
		at[str(part.name)] = o
		var size: Array = part.get("size", [1, 1, 1])
		var ex := Vector2.ZERO
		match str(part.shape):
			"sphere", "cyl", "cone":
				ex = Vector2(float(size[0]), float(size[2]))
			"box":
				ex = Vector2(float(size[0]) * 0.5, float(size[2]) * 0.5)
			"limb":
				var r := maxf(float(size[0]), float(size[1]))
				ex = Vector2(r, r)
			"ring":
				ex = Vector2(float(size[0]) + float(size[1]), float(size[2]) + float(size[1]))
			_:
				continue  # (prisms: fins and wings; capes)
		lx = maxf(lx, absf(o.x) + ex.x)
		lz = maxf(lz, absf(o.z) + ex.y)
	var k := float(d.get("scale", 1.0))
	_footprints[key] = Vector2(lx, lz) * k
	return _footprints[key]


## Every part's mesh (tests).
func mesh_count() -> int:
	return _part_count  # (the parts it's built from, merged or not)


## The animations it has (tests: one for each of its sprite's).
func anims() -> Array:
	return (def_of(type).get("anims", {}) as Dictionary).keys()
