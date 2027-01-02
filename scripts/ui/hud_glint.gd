class_name HudGlint extends Control

## A moving icon on the top bar (the island's globe, the team's coins, the crowns, the green coins): drawn live,
## over a still slot of the same size inside a cached plate (UiCache only makes its picture again when something
## changes, so anything that moves every frame stays out of it). Each frame it sits where its slot is, shows when
## the slot shows and fades with it. All of it is a shader on the clock the rest of the game's colours run on
## (Rainbow): presentation only.

const SHINE_GLSL := """
shader_type canvas_item;
uniform float rainbow = 0.0;    // 1: the picture's light parts take the rainbow's colour of the moment (Rainbow)
uniform float shine = 1.0;      // how bright the shimmer that sweeps across is
uniform float period = 3.2;     // seconds between sweeps
uniform float phase = 0.0;

vec3 hsv_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

//SHARP
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	vec4 t = textureGrad(TEXTURE, sharp_px(px, fwidth(px)) * TEXTURE_PIXEL_SIZE, dFdx(UV), dFdy(UV));  // (Hud.SHARP_FN)
	vec3 c = t.rgb;
	if (rainbow > 0.5) {
		float v = max(c.r, max(c.g, c.b));
		c = hsv_rgb(vec3(fract(0.55 + TIME / 14.0), 0.62, v));  // (Rainbow.CYCLE, BASE_HUE: the ? boxes' colour)
	}
	float at = fract((TIME + phase) / period) * 2.6 - 0.8;   // the band's place along the diagonal
	float d = (UV.x + UV.y) * 0.5 - at;
	float band = exp(-d * d / 0.003) * shine;
	float lit = max(max(c.r, c.g), c.b);
	c += vec3(band * 0.8 * smoothstep(0.08, 0.3, lit));       // (the ink outline stays dark)
	COLOR = vec4(c, t.a) * t * tint;
}
"""

## A shimmer across a label (a card's coin count): the same sweep as SHINE_GLSL's, by where on the label each
## glyph is; the ink outline stays dark.
const TEXT_GLSL := """
shader_type canvas_item;
uniform float shine = 1.0;
uniform float period = 3.2;
uniform float phase = 0.0;
uniform vec2 box = vec2(100.0, 30.0);
uniform int hues_n = 0;         // white letters take these colours in turn, each melting into the next (a stack's "+3")
uniform vec4 hues[24] : source_color;
//SHARP
varying vec2 at;
varying vec4 tint;

void vertex() {
	at = VERTEX / max(box, vec2(1.0));
	tint = COLOR;
}

void fragment() {
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	vec4 c = tint * textureGrad(TEXTURE, sharp_px(px, fwidth(px)) * TEXTURE_PIXEL_SIZE, dFdx(UV), dFdy(UV));  // (Hud.SHARP_FN)
	if (hues_n > 0) {
		float turn = fract(TIME / (1.6 * float(hues_n))) * float(hues_n) - at.x * 0.35 + float(hues_n);
		int a = int(floor(turn)) % hues_n;
		c.rgb *= mix(hues[a].rgb, hues[(a + 1) % hues_n].rgb, smoothstep(0.35, 1.0, fract(turn)));
	}
	float pos = fract((TIME + phase) / period) * 2.6 - 0.8;
	float d = (at.x + at.y) * 0.5 - pos;
	float band = exp(-d * d / 0.006) * shine;
	float lit = max(max(c.r, c.g), c.b);
	c.rgb += vec3(band * 0.75 * smoothstep(0.3, 0.6, lit));
	COLOR = c;
}
"""

const GLOBE_GLSL := """
shader_type canvas_item;
uniform vec3 sea : source_color = vec3(0.2, 0.5, 0.95);
uniform vec3 land : source_color = vec3(0.35, 0.8, 0.35);
uniform vec3 high : source_color = vec3(0.95, 0.95, 0.9);   // tops of the land (snow, sand, glow)
uniform vec3 ink : source_color = vec3(0.09, 0.07, 0.14);
uniform float land_amt = 0.5;    // how much is land
uniform float high_amt = 0.25;   // how much of the land is its tops
uniform float clouds = 0.3;
uniform float glow = 0.0;        // the tops glow (lava, spores)
uniform float ring = 0.0;        // a ring round it (Planet Zorb)
uniform vec3 ring_col : source_color = vec3(1.0, 0.8, 0.4);
uniform float seed = 0.0;
uniform float spin = 0.06;       // turns a second

float h3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) {
	return n3(p) * 0.55 + n3(p * 2.1) * 0.3 + n3(p * 4.3) * 0.15;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float ringk = ring;
	float r = 0.84 - ringk * 0.14;           // (smaller with a ring, so the ring fits)
	vec2 p = q / r;
	float d = length(p);
	float px = fwidth(d);
	vec4 col = vec4(0.0);
	// the ring's back half, behind the ball
	vec2 rq = vec2(q.x, (q.y + q.x * 0.28) * 3.4);
	float rd = abs(length(rq) - 0.9);
	float ring_a = ringk * (1.0 - smoothstep(0.07, 0.07 + fwidth(rd) * 1.5, rd));
	float ring_ink = ringk * (1.0 - smoothstep(0.13, 0.13 + fwidth(rd) * 1.5, rd));
	if (rq.y < 0.0) {
		col = mix(col, vec4(ink, 1.0), ring_ink);
		col = mix(col, vec4(ring_col * 0.8, 1.0), ring_a);
	}
	if (d < 1.0 + px * 2.0) {
		float z = sqrt(max(1.0 - d * d, 0.0));
		vec3 n = vec3(p.x, -p.y, z);
		float a = TIME * spin * 6.2831853 + seed * 7.0;
		vec3 s = vec3(n.x * cos(a) + n.z * sin(a), n.y, -n.x * sin(a) + n.z * cos(a));
		float h = fbm(s * 2.2 + vec3(seed * 3.1, seed * 1.7, 0.0));
		float cut = 1.0 - land_amt;
		float is_land = smoothstep(cut - 0.02, cut + 0.02, h);
		float is_high = smoothstep(cut + (1.0 - cut) * (1.0 - high_amt) - 0.02, cut + (1.0 - cut) * (1.0 - high_amt) + 0.02, h);
		vec3 c = mix(sea * (0.85 + 0.3 * h), land, is_land);
		c = mix(c, high, is_high * is_land);
		// the globe's lines (🌐): a few meridians and parallels, faint
		float lon = atan(s.x, s.z) / 6.2831853 * 6.0;
		float lat = asin(clamp(s.y, -1.0, 1.0)) / 3.14159265 * 6.0;
		float gl = min(abs(fract(lon) - 0.5), abs(fract(lat) - 0.5));
		float gw = fwidth(lon) + fwidth(lat);
		c = mix(c, c * 1.3 + 0.08, 0.35 * (1.0 - smoothstep(0.5 - gw * 1.2, 0.5 - gw * 0.2, 0.5 - gl)) * z);
		// clouds drift a little faster than the land
		float ca = a * 1.4;
		vec3 cs = vec3(n.x * cos(ca) + n.z * sin(ca), n.y, -n.x * sin(ca) + n.z * cos(ca));
		float cl = smoothstep(0.62, 0.72, fbm(cs * 3.0 + vec3(9.0 + seed, 2.0, 5.0))) * clouds;
		c = mix(c, vec3(1.0), cl * 0.85);
		// lit from the top left, a soft rim, the tops glowing on a dark side
		float light = clamp(dot(n, normalize(vec3(-0.5, 0.6, 0.65))), 0.0, 1.0);
		c *= 0.45 + 0.7 * light;
		c += high * is_high * is_land * glow * 0.6;
		c += vec3(0.25, 0.35, 0.5) * pow(1.0 - z, 3.0) * 0.6;
		// the ink edge, smooth
		float inside = 1.0 - smoothstep(1.0 - px, 1.0 + px, d);
		float edge = smoothstep(0.86 - px, 0.86 + px, d);
		vec4 ball = vec4(mix(c, ink, edge * smoothstep(0.86, 0.9, d)), 1.0);
		ball.rgb = mix(ball.rgb, ink, smoothstep(0.88, 0.92, d));
		col = mix(col, ball, inside);
	}
	// the ring's front half, over the ball
	if (rq.y >= 0.0) {
		col = mix(col, vec4(ink, 1.0), ring_ink);
		col = mix(col, vec4(ring_col, 1.0), ring_a);
	}
	COLOR = vec4(col.rgb, col.a) * COLOR;
}
"""

## Each island's globe (Session.WORLDS order): sea, land, tops, how much land, tops, clouds, glow, ring.
const GLOBES := [
	{"sea": "#3a8ff0", "land": "#5ccf55", "high": "#f4f1dc", "land_amt": 0.5, "high_amt": 0.12, "clouds": 0.5},   # Sunny Meadows
	{"sea": "#5fc4e8", "land": "#dceefa", "high": "#ffffff", "land_amt": 0.6, "high_amt": 0.5, "clouds": 0.35},   # Frost Peaks
	{"sea": "#3a2458", "land": "#4a5a48", "high": "#b48cff", "land_amt": 0.55, "high_amt": 0.25, "clouds": 0.4, "glow": 0.6},   # Spooky Hollow
	{"sea": "#e0531e", "land": "#3a2a2a", "high": "#ffb030", "land_amt": 0.62, "high_amt": 0.18, "clouds": 0.15, "glow": 0.9},   # Dragon's Roost
	{"sea": "#3aa0c8", "land": "#d8873e", "high": "#a8502a", "land_amt": 0.66, "high_amt": 0.3, "clouds": 0.2},   # Wild West
	{"sea": "#22c4c0", "land": "#f0d890", "high": "#4cc25a", "land_amt": 0.32, "high_amt": 0.45, "clouds": 0.4},   # Pirate Cove
	{"sea": "#3a9ad8", "land": "#f2c860", "high": "#e08a3a", "land_amt": 0.78, "high_amt": 0.2, "clouds": 0.1},   # Sunscorch Desert
	{"sea": "#b04ae0", "land": "#9cf04a", "high": "#ffe85a", "land_amt": 0.45, "high_amt": 0.2, "clouds": 0.25, "glow": 0.4, "ring": 1.0, "ring_col": "#ffd27a"},   # Planet Zorb
]

static var _shine: Shader
static var _globe: Shader
static var _person: Texture2D
static var _bag: Texture2D
static var _plus: Texture2D
static var _shared: ShaderMaterial

var slot: Control   # the still place in the plate it draws over
var grow := 1.0     # drawn this much bigger than its slot, round its middle (a big icon in a slim plate)
var nudge := Vector2.ZERO  # moved by this much of its size (a picture that sits low in its frame: up)


## The slot to put in a plate (its size) and the live glint over it, kept on the HUD's glint layer.
static func make(hud: Hud, px: Vector2) -> HudGlint:
	var g := HudGlint.new()
	g.slot = Control.new()
	g.slot.custom_minimum_size = px
	g.slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.size = px
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_glint(g)
	return g


static func shine_material(rainbow: bool, phase := 0.0, shine := 1.0) -> ShaderMaterial:
	if _shine == null:
		_shine = Shader.new()
		_shine.code = SHINE_GLSL.replace("//SHARP", Hud.SHARP_FN)
	var m := ShaderMaterial.new()
	m.shader = _shine
	m.set_shader_parameter("rainbow", 1.0 if rainbow else 0.0)
	m.set_shader_parameter("phase", phase)
	m.set_shader_parameter("shine", shine)
	return m


func _pic(tex: Texture2D, mat: Material, rect: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.material = mat
	t.anchor_left = rect.position.x
	t.anchor_top = rect.position.y
	t.anchor_right = rect.end.x
	t.anchor_bottom = rect.end.y
	add_child(t)
	return t


## The island's globe (🌐), coloured and patterned as island `w` is; -1: a meadow one.
static func globe(hud: Hud, w: int, px := 34.0) -> HudGlint:
	var g := make(hud, Vector2(px, px))
	if _globe == null:
		_globe = Shader.new()
		_globe.code = GLOBE_GLSL
	var look: Dictionary = GLOBES[clampi(w, 0, GLOBES.size() - 1)]
	var m := ShaderMaterial.new()
	m.shader = _globe
	for k: String in look:
		var v: Variant = look[k]
		m.set_shader_parameter(k, Color(v) if v is String else v)
	m.set_shader_parameter("seed", float(maxi(w, 0)) * 1.37 + 0.4)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = m
	g.add_child(r)
	return g


## A shimmer over a picture already in a plate (a player card's coin): the still one turns see-through, this draws
## it live in its place, the same picture, shimmering.
static func over(hud: Node, icon: TextureRect, phase := 0.0, tiers := false) -> HudGlint:
	var g := HudGlint.new()
	g.slot = icon
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hud is Hud:
		(hud as Hud).add_glint(g)
	else:
		hud.add_child(g)  # (a menu of its own, over the HUD: the inventory's purse)
	if _shared == null:  # (one material for them all: every card's coin is drawn in one go)
		_shared = shine_material(false, 0.0)
	var t := g._pic(icon.texture, _shared if phase == 0.0 else shine_material(false, phase), Rect2(0, 0, 1, 1))
	t.texture_filter = icon.texture_filter if icon.texture_filter != CanvasItem.TEXTURE_FILTER_PARENT_NODE \
		else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.self_modulate.a = 0.0
	g.set_meta(&"copy", t)
	if tiers:  # gold, silver, bronze, in step with the top bar's crowns
		t.name = "Coin1"
		for n in [2, 3]:
			var o := g._pic(Hud.coin_tier_icon(n), t.material, Rect2(0, 0, 1, 1))
			o.texture_filter = t.texture_filter
			o.name = "Coin%d" % n
		g.set_meta(&"tiers", true)
		if hud is Hud:
			g.get_parent().move_child(g, 0)  # (every card's coin next to the others', their counts after: drawn in one go each)
	return g


## A label drawn again over itself with a shimmer sweeping across (the cards' coin counts): its text kept in step.
static func text_over(hud: Hud, label: Label) -> HudGlint:
	var g := HudGlint.new()
	g.slot = label
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_glint(g)
	var l := label.duplicate() as Label
	l.set_anchors_preset(Control.PRESET_TOP_LEFT)  # (sized and scaled as the label is drawn: _process)
	l.position = Vector2.ZERO
	l.z_index = 0
	g.add_child(l)
	label.self_modulate.a = 0.0
	g.set_meta(&"text", l)
	return g


## The same over how many more are on a stack's card: in everyone's colours, one melting into the next (`set_hues`).
static func hues_over(hud: Hud, label: Label) -> HudGlint:
	var g := text_over(hud, label)
	label.self_modulate.a = 1.0
	var m := ShaderMaterial.new()
	m.shader = _text_shader()
	m.set_shader_parameter("period", 2.4)
	var l := g.get_meta(&"text") as Label
	l.material = m
	l.add_theme_color_override("font_color", Color.WHITE)
	g.set_meta(&"hues", m)
	label.set_meta(&"hues", m)
	return g


## `colours` for a label `hues_over` is over; none: the label itself shows, in its own colour.
static func set_hues(label: Label, colours: PackedColorArray) -> void:
	var m := label.get_meta(&"hues", null) as ShaderMaterial
	if m == null:
		return
	label.self_modulate.a = 1.0 if colours.is_empty() else 0.0
	var out := PackedColorArray()
	for i in 24:
		out.append(colours[i] if i < colours.size() else Color.WHITE)
	m.set_shader_parameter("hues", out)
	m.set_shader_parameter("hues_n", mini(colours.size(), 24))


static var _text: Shader
static var _text_mats := {}  # how tall a count is (px) -> its shimmer, shared


static func _text_shader() -> Shader:
	if _text == null:
		_text = Shader.new()
		_text.code = TEXT_GLSL.replace("//SHARP", Hud.SHARP_FN)
	return _text


## The team's coins: a player's outline in the rainbow's colour of the moment with a coin peeking out behind it,
## both shimmering (everyone's coins, together).
static func team(hud: Hud, px := 44.0) -> HudGlint:
	var g := make(hud, Vector2(px * 1.1, px))
	g._pic(Hud.coin_icon(), shine_material(false, 0.0), Rect2(0.44, 0.0, 0.56, 0.62))
	g._pic(person(), shine_material(true, 0.25), Rect2(0.0, 0.08, 0.8, 0.92))
	return g


## This level's new coins (a 2D level's top bar): a coin bag sticking up behind on the right, a shimmering coin in
## front and a green plus at its top left.
static func new_coins(hud: Hud, px := 40.0) -> HudGlint:
	var g := make(hud, Vector2(px * 1.25, px))
	g._pic(bag(), null, Rect2(0.32, -0.14, 0.74, 0.92))
	var m := shine_material(false, 0.3)
	for n in [1, 2, 3]:  # gold, silver, bronze, in step with the player cards' coins (and the crowns)
		var c := g._pic(Hud.coin_icon() if n == 1 else Hud.coin_tier_icon(n), m, Rect2(0.0, 0.2, 0.76, 0.84))
		c.name = "Coin%d" % n
	g.set_meta(&"tiers", true)
	g.set_meta(&"top", g._pic(plus(), null, Rect2(-0.12, -0.1, 0.46, 0.52)))  # (kept over the coins as they fade)
	g.set_process(true)
	return g


## A coin bag, smooth: a round sack, cinched at the neck under a frilled top, a rope tie; lit from the top left,
## an ink edge (the new coins' icon).
static func bag() -> Texture2D:
	if _bag == null:
		_bag = HudArt.ready_made("bag", paint_bag)
	return _bag


static func paint_bag() -> Image:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var ink := Color(0.09, 0.07, 0.14)
	var cloth := Color(0.78, 0.56, 0.32)
	var dark := Color(0.52, 0.33, 0.18)
	var rope := Color(0.95, 0.78, 0.38)
	var line := 6.0
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			# the sack: a squashed circle, wider at the bottom
			var q := (p - Vector2(64, 84)) / Vector2(46, 40)
			var body := (q.length() - 1.0) * 42.0
			# the neck: a short waist between the sack and the frill
			var nq := (p - Vector2(64, 44)).abs() - Vector2(15, 10)
			var neck := Vector2(maxf(nq.x, 0.0), maxf(nq.y, 0.0)).length() + minf(maxf(nq.x, nq.y), 0.0) - 4.0
			# the frill: a fan opening upward over the neck, its top edge scalloped
			var fq := (p - Vector2(64, 26)) / Vector2(30, 16)
			var frill := (fq.length() - 1.0) * 20.0
			frill = maxf(frill, p.y - 38.0)
			frill = maxf(frill, 14.0 - p.y + 4.0 * absf(sin((p.x - 34.0) * 0.21)))
			var d := minf(minf(body, neck), frill)
			var a := clampf(0.5 - d, 0.0, 1.0)
			if a <= 0.0:
				continue
			var lit := clampf(0.5 + (64.0 - p.x) * 0.006 + (70.0 - p.y) * 0.004, 0.0, 1.0)
			var c := dark.lerp(cloth, lit)
			if body < 0.0:  # a soft fold down the sack and a lighter patch top-left
				c = c.lerp(dark, clampf(1.0 - absf(p.x - 76.0 - (p.y - 84.0) * 0.25) / 5.0, 0.0, 1.0) * 0.35)
				c = c.lerp(Color(1, 0.9, 0.7), clampf(1.0 - p.distance_to(Vector2(46, 70)) / 16.0, 0.0, 1.0) * 0.35)
			var edge := clampf(d + line + 0.5, 0.0, 1.0)
			# the rope tie round the neck, with its own ink edge
			var tie := absf(p.y - 46.0) - 4.5
			if tie < 0.0 and d < -line * 0.5:
				c = rope.lerp(Color(0.7, 0.5, 0.2), clampf((p.y - 44.0) / 6.0, 0.0, 1.0))
			edge = maxf(edge, clampf(1.5 - absf(tie), 0.0, 1.0) * clampf(-d, 0.0, 1.0))
			# the line where the sack meets the neck and the frill meets the neck
			if neck < 0.0 or frill < 0.0:
				edge = maxf(edge, clampf(line * 0.4 - absf(body + line * 0.2), 0.0, 1.0) * float(p.y > 50.0))
				edge = maxf(edge, clampf(line * 0.4 - absf(frill + line * 0.2), 0.0, 1.0) * float(p.y > 30.0))
			img.set_pixel(x, y, Color(c.lerp(ink, edge), a))
	img.generate_mipmaps()
	return img


## A bright green plus with an ink edge (more of something: the new coins).
static func plus() -> Texture2D:
	if _plus == null:
		_plus = HudArt.ready_made("plus", paint_plus)
	return _plus


static func paint_plus() -> Image:
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var ink := Color(0.09, 0.07, 0.14)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5) - Vector2(48, 48)
			var d := 1e9
			for arm in [Vector2(38, 15), Vector2(15, 38)]:  # (two rounded bars, crossed)
				var q: Vector2 = p.abs() - arm + Vector2(8, 8)
				d = minf(d, Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - 8.0)
			var a := clampf(0.5 - d, 0.0, 1.0)
			if a <= 0.0:
				continue
			var lit := clampf(0.6 - (p.x + p.y) * 0.008, 0.0, 1.0)
			var c := Color(0.2, 0.7, 0.25).lerp(Color(0.6, 1.0, 0.5), lit)
			var edge := clampf(d + 7.0 + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(c.lerp(ink, edge), a))
	img.generate_mipmaps()
	return img


## The crowns: gold, silver and bronze fading one into the next, shimmering.
static func crowns(hud: Hud, px := 46.0) -> HudGlint:
	var g := make(hud, Vector2(px, px))
	for n in 3:
		var t := g._pic(Hud.sprite_icon(Art.crown_sheet(n + 1)), shine_material(false, 0.1), Rect2(0, 0, 1, 1))
		t.name = "Crown%d" % (n + 1)
	g.set_process(true)
	g.set_meta(&"crowns", true)
	return g


## The verse scrolls: one whose stamp melts through the verses' colours (VerseWax; the shader does it all).
static func scrolls(hud: Hud, px := 40.0) -> HudGlint:
	var g := make(hud, Vector2(px, px))
	g._pic(Art.icon("scroll"), VerseWax.fade(), Rect2(0, 0, 1, 1)).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return g


## Sprouts (Followers kinds `kinds`, each once): their 3D models' pictures (once IconStudio has drawn them), one
## fading into the next.
static func sprouts(hud: Hud, kinds: Array, px := 42.0) -> HudGlint:
	var g := make(hud, Vector2(px, px))
	var list: Array = []
	for k: Variant in kinds:
		if not list.has(int(k)):
			list.append(int(k))
	if list.is_empty():
		list.append(0)
	for i in list.size():
		var t := g._pic(Hud.pet_icon_edged(int(list[i])), null, Rect2(0, 0, 1, 1))
		t.name = "Kind%d" % i
		t.set_meta(&"kind", int(list[i]))
	g.set_meta(&"cycle", list.size())
	g.set_process(true)
	return g


## A coin kind's icon (the green coins), shimmering.
static func coin(hud: Hud, sheet: String, px := 40.0) -> HudGlint:
	var g := make(hud, Vector2(px, px))
	g._pic(Hud.sprite_icon(sheet), shine_material(false, 0.5), Rect2(0, 0, 1, 1))
	return g


## A player's outline, smooth (the team coins' icon): a round head over rounded shoulders, the arms down its
## front, an ink edge; lit from the top left. Greys only, so the rainbow tints it (SHINE_GLSL).
static func person() -> Texture2D:
	if _person == null:
		_person = HudArt.ready_made("person", paint_person)
	return _person


static func paint_person() -> Image:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var ink := Color(0.09, 0.07, 0.14)
	var head := Vector2(64, 37)
	var hr := 25.0
	var line := 6.0
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var dh := p.distance_to(head) - hr
			# the body: a box with round shoulders, cut off at the bottom
			var bc := Vector2(64, 104)
			var bh := Vector2(44, 40)
			var q := (p - bc).abs() - bh + Vector2(24, 24)
			var db := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - 24.0
			db = maxf(db, p.y - 125.0)
			var d := minf(dh, db)
			var a := clampf(0.5 - d, 0.0, 1.0)
			if a <= 0.0:
				continue
			var shade := clampf(0.78 + (64.0 - p.x) * 0.0025 + (64.0 - p.y) * 0.0016, 0.55, 1.0)
			var c := Color(shade, shade, shade)
			var edge := clampf(d + line + 0.5, 0.0, 1.0)  # (the outline's band inside the edge)
			if db < 0.0:  # the head's own outline, over the shoulders
				edge = maxf(edge, clampf(line * 0.5 - absf(dh + line * 0.5) + 0.5, 0.0, 1.0))
			# the arms: two strokes down the front, a little apart, with round hands
			for side in [-1.0, 1.0]:
				var a0 := Vector2(64 + side * 24, 84)
				var a1 := Vector2(64 + side * 20, 114)
				var t := clampf((p - a0).dot(a1 - a0) / (a1 - a0).length_squared(), 0.0, 1.0)
				var da := p.distance_to(a0.lerp(a1, t)) - 3.2
				edge = maxf(edge, clampf(0.5 - da, 0.0, 1.0) * (1.0 if db < 0.0 else 0.0))
			img.set_pixel(x, y, Color(c.lerp(ink, edge), a))
	img.generate_mipmaps()
	return img


## Words that change many times a second (the level's clock), drawn live over their place in a plate: `label` keeps
## the room (see-through, its own text left alone), so the HUD's kept picture isn't made again for them. Say them with say().
static func words(hud: Hud, label: Label) -> HudGlint:
	var g := HudGlint.new()
	g.slot = label
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_glint(g)
	var l := Label.new()
	l.name = "Words"
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = label.vertical_alignment
	l.add_theme_font_override("font", label.get_theme_font("font"))
	l.add_theme_color_override("font_color", label.get_theme_color("font_color"))
	g.add_child(l)
	label.self_modulate.a = 0.0
	g.set_meta(&"words", l)
	return g


func say(text: String) -> void:
	var l := get_meta(&"words") as Label
	if l.text == text:
		return
	l.text = text
	if (slot as Label).text.length() != text.length():  # (as much room as the widest it can be)
		var room := ""
		for ch in text:
			room += "0" if ch >= "0" and ch <= "9" else ch
		(slot as Label).text = room


var _tags := {}            # what it is (its metas), looked up once: has_meta() for every icon every frame adds up
var _was := Rect2(INF, INF, INF, INF)   # where its slot was, as last laid out
var _fade_i := -1
var _fade_f := -1.0


var _calm := 0  # frames since anything about it changed


func _process(_dt: float) -> void:
	if slot == null or not is_instance_valid(slot):
		queue_free()
		return
	if not slot.is_visible_in_tree() or (slot.self_modulate.a > 0.0 and has_meta(&"hues")):  # (set_hues: none)
		visible = false
		_calm = 0
		return
	if _calm > 30 and (Engine.get_process_frames() + get_index()) % 4 != 0:  # (nothing's moved for a while: a look now and then)
		return
	_calm += 1
	var a := 1.0
	var n: Node = slot
	while n is CanvasItem:
		a *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	visible = a > 0.01
	if not visible:
		_calm = 0
		return
	if modulate.a != a:
		_calm = 0
		modulate.a = a
	if _tags.is_empty():
		_tags[&""] = true
		for m in get_meta_list():
			_tags[m] = get_meta(m)
	var r := slot.get_global_rect()
	r = r.grow_individual(r.size.x * (grow - 1.0) * 0.5, r.size.y * (grow - 1.0) * 0.5,
		r.size.x * (grow - 1.0) * 0.5, r.size.y * (grow - 1.0) * 0.5)
	var at := r.position + nudge * r.size
	if get_parent() is Control:  # (in a menu that isn't at the corner: its own place in there)
		at -= (get_parent() as Control).global_position
	if position != at:
		_calm = 0
		position = at
	var moved := r != _was  # (its slot's size or place: only then is a label laid out again)
	if moved:
		_calm = 0
		_was = r
		size = r.size
	elif _tags.has(&"tiers") or _tags.has(&"crowns") or _tags.has(&"cycle"):  # (these turn by themselves)
		_calm = 0
	if _tags.has(&"copy"):  # (the picture it stands in for may change: a new HUD style)
		var t := _tags[&"copy"] as TextureRect
		var src := (slot as TextureRect).texture
		if t.texture != src:
			t.texture = src
			if _tags.has(&"tiers"):  # (a new HUD style: its silver and bronze too)
				for tier in [2, 3]:
					(get_node("Coin%d" % tier) as TextureRect).texture = Hud.coin_tier_icon(tier)
	if _tags.has(&"tiers"):
		if _fade("Coin%d", 1, 3, 2.5) and _tags.has(&"top"):  # (the crowns' own clock: the same coin as the crown at the top)
			move_child(_tags[&"top"] as Node, -1)
	if _tags.has(&"text"):
		var l := _tags[&"text"] as Label
		var src := slot as Label
		if l.text != src.text:
			l.text = src.text
		if moved:
			_fit_text(l, src)
	if moved and _tags.has(&"words"):
		_fit_words(_tags[&"words"] as Label, slot as Label, r)
	if _tags.has(&"crowns"):  # gold, silver, bronze: each held a while, then fading into the next
		_fade("Crown%d", 1, 3, 2.5)
	if _tags.has(&"cycle"):  # the sprouts, the same way
		if Engine.get_process_frames() % 20 == 0:  # (each its 3D model's picture once that's drawn)
			for c: Node in get_children():
				if c.has_meta(&"kind"):
					var tex := Hud.pet_icon_edged(int(c.get_meta(&"kind")))
					if (c as TextureRect).texture != tex:
						(c as TextureRect).texture = tex
		_fade("Kind%d", 0, int(_tags[&"cycle"]), 2.0)


## As big as the card draws it: its font made that size, so the letters stay sharp - scaling the label would stretch
## small letters up, blurred.
func _fit_text(l: Label, src: Label) -> void:
	var k := src.get_global_transform().get_scale().x
	if not is_equal_approx(float(get_meta(&"k", 0.0)), k):
		set_meta(&"k", k)
		l.add_theme_font_size_override("font_size", maxi(roundi(src.get_theme_font_size("font_size") * k), 1))
		l.add_theme_constant_override("outline_size", roundi(src.get_theme_constant("outline_size") * k))
	l.scale = Vector2.ONE
	l.size = src.size * k
	var high := roundi(l.size.y)
	if has_meta(&"hues"):  # (its own: a stack's colours)
		(l.material as ShaderMaterial).set_shader_parameter("box", Vector2(high * 1.6, high))
		return
	if int(get_meta(&"high", -1)) != high:  # (one material for every count this tall: they're all drawn in one go)
		set_meta(&"high", high)
		if not _text_mats.has(high):
			var m := ShaderMaterial.new()
			m.shader = _text_shader()
			m.set_shader_parameter("box", Vector2(high * 2.4, high))
			_text_mats[high] = m
		l.material = _text_mats[high]


func _fit_words(w: Label, from: Label, r: Rect2) -> void:
	var wk := from.get_global_transform().get_scale().x
	if not is_equal_approx(float(get_meta(&"k", 0.0)), wk):  # (as big as the plate draws it, by its font: sharp)
		set_meta(&"k", wk)
		w.add_theme_font_size_override("font_size", maxi(roundi(from.get_theme_font_size("font_size") * wk), 1))
		for it: String in ["outline_size", "shadow_offset_x", "shadow_offset_y", "shadow_outline_size"]:
			w.add_theme_constant_override(it, roundi(from.get_theme_constant(it) * wk))
		for col: String in ["font_outline_color", "font_shadow_color"]:
			w.add_theme_color_override(col, from.get_theme_color(col))
	if w.size != r.size:
		w.size = r.size


## `n` children named `fmt` % (base..base+n-1): each held `hold` seconds, then fading into the next. True if one was put on top.
func _fade(fmt: String, base: int, n: int, hold: float) -> bool:
	if n <= 1:
		return false
	var t := fmod(Time.get_ticks_msec() / 1000.0, hold * n) / hold
	var i := int(t)
	var f := smoothstep(0.6, 1.0, t - float(i))
	if i == _fade_i and f == _fade_f:  # (held: most of the time nothing's fading)
		return false
	_fade_i = i
	_fade_f = f
	var nxt := get_node(fmt % ((i + 1) % n + base)) as CanvasItem
	for k in n:
		var c := get_node(fmt % (k + base)) as CanvasItem
		c.modulate.a = 1.0 if k == i else (f if c == nxt else 0.0)
	if f > 0.0 and nxt.get_index() != get_child_count() - 1:  # (the one fading in goes on top)
		move_child(nxt, -1)
		return true
	return false
