class_name VerseWax

## The colour of each verse's wax stamp: a verse scroll's seal (and its ribbon) is its verse's own colour wherever it's
## seen - lying in a level or on an island, held overhead, in the words that pop up, in the achievements. Worked out
## from the verse's number (MapFaith.scroll_place, level_place), never saved, and only for show: the game never reads it.

## Twenty waxes, in an order that keeps neighbours far apart (an island's six scrolls all differ: tests/sim_test).
## tools/make_faith_icons.py reads them from here and draws the scroll's sheet with a row for each: run it after a change.
const COLORS: Array[Color] = [
	Color("#d6303e"),  # crimson
	Color("#2f62d8"),  # royal blue
	Color("#eba21c"),  # amber
	Color("#8a3fd0"),  # violet
	Color("#3f9f3a"),  # leaf green
	Color("#f0709e"),  # rose
	Color("#138f96"),  # teal
	Color("#e8641c"),  # burnt orange
	Color("#27386f"),  # midnight blue
	Color("#9cc21e"),  # lime
	Color("#cc2a93"),  # magenta
	Color("#4fb4ea"),  # sky blue
	Color("#8a5030"),  # chestnut
	Color("#4fcf9f"),  # mint
	Color("#701d4c"),  # plum
	Color("#b4bccb"),  # silver
	Color("#ff8a70"),  # coral
	Color("#1f6844"),  # forest green
	Color("#b395ee"),  # lavender
	Color("#4a4650"),  # charcoal
]
const HOLD := 2.5  # seconds each colour stays on a picture that stands for every scroll (fade)

## The scroll's picture with its stamp melting from one colour into the next: the sheet has a row for each, so it's the
## same spot on two rows, mixed. On the shader's own clock (no script runs for it).
const FADE_GLSL := """
shader_type canvas_item;
uniform float rows = 20.0;
uniform float hold = 2.5;

//SHARP
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

vec4 wax(vec2 at, float row, vec2 dx, vec2 dy) {
	return textureGrad(TEXTURE, at + vec2(0.0, row / rows), dx, dy);
}

void fragment() {
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	vec2 at = sharp_px(px, fwidth(px)) * TEXTURE_PIXEL_SIZE;  // (Hud.SHARP_FN)
	float turn = fract(TIME / (hold * rows)) * rows;
	float row = floor(turn);
	COLOR = tint * mix(wax(at, row, dFdx(UV), dFdy(UV)), wax(at, mod(row + 1.0, rows), dFdx(UV), dFdy(UV)),
		smoothstep(0.55, 1.0, turn - row));
}
"""

static var _fade: ShaderMaterial


## Which of COLORS verse `n`'s stamp is.
static func index(n: int) -> int:
	return posmod(n, COLORS.size())


## Verse `n`'s stamp colour.
static func colour(n: int) -> Color:
	return COLORS[index(n)]


## The "scroll" sheet's animation with verse `n`'s stamp.
static func anim(n: int) -> String:
	return "wax%d" % index(n)


## The scroll's picture with verse `n`'s stamp.
static func icon(n: int) -> Texture2D:
	return Art.frames("scroll").get_frame_texture(anim(n), 0)


## For a picture that stands for every scroll (Art.icon("scroll"), its sheet's first row): its stamp goes slowly through
## all the colours.
static func fade() -> ShaderMaterial:
	if _fade == null:
		var sh := Shader.new()
		sh.code = FADE_GLSL.replace("//SHARP", Hud.SHARP_FN)
		_fade = ShaderMaterial.new()
		_fade.shader = sh
		_fade.set_shader_parameter("rows", float(COLORS.size()))
		_fade.set_shader_parameter("hold", HOLD)
	return _fade


## The 3D scroll's stamp, facing +z from its middle: a poured blob of wax with an uneven edge, a raised rim, a pressed face and a cross
## standing up from it. Each colour built once and shared.
static var _seals := {}  # index -> ArrayMesh
static var _seal_mat: StandardMaterial3D


static func clear_cache() -> void:
	_seals.clear()
	_seal_mat = null
	_fade = null


static func seal(n: int) -> MeshInstance3D:
	var i := index(n)
	if not _seals.has(i):
		_seals[i] = _build_seal(COLORS[i])
	if _seal_mat == null:
		_seal_mat = MapBuilder.flat(Color.WHITE)
		_seal_mat.vertex_color_use_as_albedo = true
		_seal_mat.vertex_color_is_srgb = MapBuilder.VCOL_SRGB
		_seal_mat.roughness = 0.3  # (wax: a soft sheen)
		_seal_mat.metallic_specular = 0.5
	_seal_mat.next_pass = InkLines.hull()  # (as the style is now)
	var mi := MeshInstance3D.new()
	mi.name = "Seal"
	mi.mesh = _seals[i]
	mi.material_override = _seal_mat
	return mi


const SEAL_R := 0.115
## The wax from its middle out: [how far out (of SEAL_R), how high, how light (-1 dark .. 1 light)].
const SEAL_RINGS := [[0.0, 0.016, 0.0], [0.3, 0.016, 0.0], [0.56, 0.016, -0.05], [0.64, 0.018, -0.5], [0.7, 0.03, 0.1], [0.78, 0.038, 0.45],
	[0.87, 0.035, 0.15], [0.95, 0.022, -0.1], [1.0, 0.004, -0.35], [0.97, -0.05, -0.55]]


static func _build_seal(wax: Color) -> ArrayMesh:
	var m := EntranceModels.M.new(1)
	var dark := wax.lerp(Color(0.1, 0.03, 0.1), 0.5)
	var light := wax.lerp(Color(1.0, 0.96, 0.9), 0.42)
	var tone := func(k: float) -> Color: return wax.lerp(light if k > 0.0 else dark, absf(k))
	var wall := SEAL_RINGS.size() - 1
	var pos := func(a: int, j: int) -> Vector3:
		var ring: Array = SEAL_RINGS[j]
		var t := TAU * a / 36.0
		# (its edge ran a little as it was poured: the further out, the more uneven)
		var run := 1.0 + (0.055 * sin(t * 3.0 + 0.6) + 0.04 * sin(t * 5.0 + 2.1) + 0.02 * sin(t * 8.0)) * smoothstep(0.6, 1.0, float(ring[0]))
		var r := SEAL_R * float(ring[0]) * run
		return Vector3(cos(t) * r, sin(t) * r, float(ring[1]))
	var paint := func(p: Vector3, _n: Vector3) -> Color:
		# (each ring's own shade, lighter toward the top left where the light is)
		var far := Vector2(p.x, p.y).length() / SEAL_R
		var k := float(SEAL_RINGS[wall][2]) if p.z < 0.0 else 0.0
		if p.z >= 0.0:
			for j in range(1, wall):
				var a: Array = SEAL_RINGS[j - 1]
				var b: Array = SEAL_RINGS[j]
				if far <= float(b[0]) or j == wall - 1:
					k = lerpf(float(a[2]), float(b[2]), clampf((far - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0))
					break
		return tone.call(clampf(k + (p.y - p.x) / SEAL_R * 0.16 * smoothstep(0.3, 0.8, far), -0.8, 0.8))
	m.surface(36, wall, pos, paint, Vector3(0, 0, -0.03), true)
	# the cross pressed in it, standing up from the face, its edges in shadow
	var face := func(_p: Vector3, _n: Vector3) -> Color: return tone.call(0.55)
	var edge := func(_p: Vector3, _n: Vector3) -> Color: return tone.call(-0.45)
	for bar: Array in [[0.011, -0.052, 0.05], [0.036, 0.006, 0.027]]:  # [half as wide, its foot, its top]
		var lo := func(_x: float) -> float: return bar[1]
		var hi := func(_x: float) -> float: return bar[2]
		m.slab(-float(bar[0]), float(bar[0]), lo, hi, 0.027 if float(bar[0]) < 0.02 else 0.0265, 0.014, 1, 1, face, edge)
	return m.commit()
