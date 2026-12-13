shader_type spatial;
render_mode cull_disabled, specular_disabled;

// The open islands' ground (MapBuilder.terrain on a map with relief and "blend" layers): each grid corner carries
// how much of each of the island's grounds meets there, and every pixel picks one of them - by a dither on the
// texture's own pixel grid, so two grounds meet in a ragged pixel-art edge instead of a cell's square border.
// Steep slopes turn to rock (drawn on the slope's side, not stretched), the tallest ground to its cap (snow),
// and a broad, slow variation in the light keeps a big meadow from reading as one flat colour.
//
// Layers: 0 main, 1 alt, 2 alt2, 3 road, 4 coast, 5 rock, 6 cap. COLOR = the weights of 1-4, UV2 = 5 and 6,
// the main ground whatever is left.

uniform sampler2D atlas_px : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D atlas_ink : source_color, filter_linear_mipmap, repeat_disable;
uniform bool ink = false;
uniform vec4 rects[7];          // each layer's tile in the atlas (x, y, w, h in 0..1)
uniform float tile_px = 64.0;   // pixels across a tile
uniform float cell = 2.0;       // world units a tile spans
uniform float steep_from = 0.78;  // the up part of a normal where rock starts...
uniform float steep_full = 0.6;   // ...and where it's all rock
uniform float cap_from = 1000.0;  // world height where the cap (snow) starts
uniform float vary = 0.07;        // how strong the broad light/dark variation is
uniform vec3 ao_tint = vec3(1.0, 1.12, 0.78);
// The layers as smooth textures over the island (MapBuilder.blend_field: a texel a cell, one cell of edge round it,
// scaled up smoothly): grounds meet in curves, not the saw-teeth the corner weights make across the triangles.
uniform bool use_field = false;
uniform sampler2D field_a : filter_linear, repeat_disable;  // layers 1-4
uniform sampler2D field_b : filter_linear, repeat_disable;  // layers 5-6
uniform vec2 field_cells = vec2(1.0);  // the baked shade's lean (MapBuilder.AO_TINT: plum, as the ink sheets')

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 4x4 ordered dither, 0..1
float bayer(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

uniform vec3 rock_light : source_color = vec3(0.64, 0.6, 0.55);
uniform vec3 rock_dark : source_color = vec3(0.36, 0.33, 0.31);

// Rock, drawn rather than tiled: cracked slabs (a cell-noise pattern on the face's own side, so a cliff isn't a
// stretched texture), strata running round the mountain, lichen-dark hollows - on the texture's pixel grid in the
// pixel-art style, so it sits with the rest.
vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

vec3 rock(vec3 p, vec3 n) {
	vec2 q = abs(n.y) > 0.75 ? p.xz : (abs(n.x) > abs(n.z) ? p.zy : p.xy);
	q = floor(q * tile_px / cell / 2.0) / (tile_px / cell / 2.0);  // (pixel steps)
	vec2 g = floor(q * 0.9);
	vec2 fr = fract(q * 0.9);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = hash2(g + o);
			float d = length(o + h - fr);
			if (d < d1) { d2 = d1; d1 = d; id = g + o; }
			else if (d < d2) { d2 = d; }
		}
	}
	float crack = smoothstep(0.0, 0.07, d2 - d1);           // 0 in a crack
	float slab = hash(id);                                   // each slab its own shade
	float strata = sin(p.y * 2.3 + vnoise(p.xz * 0.2) * 3.0) * 0.5 + 0.5;
	vec3 c = mix(rock_dark, rock_light, 0.35 + slab * 0.45 + strata * 0.2);
	c *= 0.55 + 0.45 * crack;
	c = mix(c, c * vec3(0.8, 0.9, 0.75), smoothstep(0.55, 0.8, vnoise(p.xz * 0.6 + p.y)) * 0.5);  // (lichen)
	return c;
}

vec4 tile(int layer, vec2 uv) {
	vec4 r = rects[layer];
	vec2 at = r.xy + clamp(uv, vec2(0.001), vec2(0.999)) * r.zw;
	return ink ? texture(atlas_ink, at) : texture(atlas_px, at);
}

void fragment() {
	// the texture's pixel this point falls in: every choice is made per texture pixel, so edges stay crisp
	vec2 tex = floor(wpos.xz / cell * tile_px);
	vec2 cell_i = floor(wpos.xz / cell);
	vec2 f = fract(wpos.xz / cell);
	// each cell's tile turned its own way (a quarter turn or a mirror), so a field doesn't repeat in a grid
	float h = hash(cell_i);
	if (h > 0.5) { f = vec2(1.0 - f.x, f.y); }
	if (fract(h * 7.31) > 0.5) { f = f.yx; }

	float w[7];
	w[1] = COLOR.r; w[2] = COLOR.g; w[3] = COLOR.b; w[4] = COLOR.a;
	w[5] = UV2.x; w[6] = UV2.y;
	if (use_field) {
		vec2 fu = (wpos.xz / cell + 1.0) / field_cells;
		vec4 fa = texture(field_a, fu);
		vec2 fb = texture(field_b, fu).rg;
		w[1] = fa.r; w[2] = fa.g; w[3] = fa.b; w[4] = fa.a;
		w[5] = fb.r; w[6] = fb.g;
	}
	// rock on the steep, cap up high (ragged, by noise)
	float steep = smoothstep(steep_from, steep_full, wnorm.y);
	w[5] = max(w[5], steep * (1.0 - w[3]));
	float capn = vnoise(wpos.xz * 0.35) * 2.0;
	w[6] = max(w[6], step(cap_from, wpos.y + capn) * (1.0 - steep * 0.6));
	float rest = 1.0;
	for (int i = 1; i < 7; i++) { rest -= w[i]; }
	w[0] = max(rest, 0.0);

	// pick: noise nudges each weight and the biggest wins, so grounds meet in a crisp edge that wanders - with a
	// pixel dither along it in the pixel-art style
	float d = ink ? 0.0 : bayer(tex) - 0.5;
	float n2 = vnoise(wpos.xz * 1.3) * 0.65 + vnoise(wpos.xz * 4.1) * 0.35 - 0.5;
	int best = 0;
	float best_v = -10.0;
	for (int i = 0; i < 7; i++) {
		float v = w[i] + (w[i] > 0.001 ? (d * 0.3 + n2 * (i == 3 ? 0.18 : 0.5)) : -10.0);  // (roads: a crisp edge)
		if (v > best_v) { best_v = v; best = i; }
	}
	vec4 col;
	if (best == 5) {
		col = vec4(rock(wpos, wnorm), 1.0);
	} else {
		col = tile(best, f);
	}
	// the broad variation: big soft patches a little lighter, warmer, or darker
	float big = vnoise(wpos.xz * 0.025) * 0.65 + vnoise(wpos.xz * 0.07) * 0.35;
	float warm = vnoise(wpos.xz * 0.04 + 31.0);
	vec3 c = col.rgb * (1.0 + (big - 0.5) * 2.0 * vary);
	c = mix(c, c * vec3(1.06, 1.03, 0.88), clamp((warm - 0.5) * 1.6, 0.0, 1.0) * float(best <= 2));
	// the baked shade (MapBuilder._bake_ao: UV.x, 0 none): creases, cliff feet and the ground under trees
	c *= clamp(vec3(1.0) - UV.x * ao_tint, vec3(0.0), vec3(1.0));
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
