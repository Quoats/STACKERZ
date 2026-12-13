shader_type sky;

// STACKERZ's world-map skies (SkyBoxes.PRESETS sets these per world): a gradient with a glow along the
// horizon, a sun / moon / planet or two, stars, clouds (puffy or streaky), an aurora, a nebula, drifting
// sparks (embers rising, snow falling), lightning, heat shimmer. Everything's procedural: no textures.

uniform vec3 top_color : source_color = vec3(0.27, 0.55, 0.95);
uniform vec3 horizon_color : source_color = vec3(0.78, 0.9, 1.0);
uniform vec3 bottom_color : source_color = vec3(0.35, 0.45, 0.6);
uniform vec3 glow_color : source_color = vec3(1.0, 0.95, 0.85);
uniform float glow_strength = 0.3;
uniform float gradient_curve = 0.55;

uniform vec3 disc_dir = vec3(0.3, 0.32, -1.0);
uniform vec3 disc_color : source_color = vec3(1.0, 0.95, 0.8);
uniform float disc_size = 0.045;
uniform float disc_glow = 0.35;
uniform float disc_crescent = 0.0;      // > 0: a moon, this much bitten out
uniform float disc_rings = 0.0;         // > 0: a ringed planet

uniform vec3 disc2_dir = vec3(-0.6, 0.45, -1.0);
uniform vec3 disc2_color : source_color = vec3(0.8, 0.6, 1.0);
uniform float disc2_size = 0.0;
uniform float disc2_crescent = 0.0;

uniform float stars = 0.0;
uniform vec3 star_color : source_color = vec3(1.0, 1.0, 1.0);

uniform float clouds = 0.0;             // coverage, 0..1
uniform vec3 cloud_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shade : source_color = vec3(0.7, 0.76, 0.88);
uniform float cloud_scale = 1.0;
uniform float cloud_stretch = 1.0;      // > 1: long streaks
uniform float cloud_speed = 0.01;

uniform float aurora = 0.0;
uniform vec3 aurora_a : source_color = vec3(0.2, 1.0, 0.6);
uniform vec3 aurora_b : source_color = vec3(0.5, 0.3, 1.0);

uniform float nebula = 0.0;
uniform vec3 nebula_a : source_color = vec3(0.6, 0.2, 0.8);
uniform vec3 nebula_b : source_color = vec3(0.1, 0.8, 0.6);

uniform float sparks = 0.0;             // drifting bits: embers (rising) or snow (falling)
uniform float spark_rise = 1.0;         // + up, - down
uniform vec3 spark_color : source_color = vec3(1.0, 0.55, 0.2);

uniform float lightning = 0.0;
uniform float shimmer = 0.0;

float hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise2(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

// a direction on a sphere -> a 2D spot for star-like grids (stable, no seam that shows near the horizon)
vec2 sphere_uv(vec3 d) {
	return vec2(atan(d.x, -d.z) / 6.2831853 + 0.5, asin(clamp(d.y, -1.0, 1.0)) / 3.14159265 + 0.5);
}

float star_field(vec3 d, float density, float t) {
	vec2 uv = sphere_uv(d) * vec2(360.0, 180.0) * density;
	vec2 cell = floor(uv);
	vec2 f = fract(uv) - 0.5;
	float h = hash2(cell);
	if (h < 0.86) {
		return 0.0;
	}
	vec2 off = vec2(hash2(cell + 3.1), hash2(cell + 7.7)) - 0.5;
	float r = length(f - off * 0.6);
	float tw = 0.65 + 0.35 * sin(t * (1.5 + h * 4.0) + h * 40.0);
	return smoothstep(0.16, 0.0, r) * tw * (h - 0.86) * 7.0;
}

vec3 disc(vec3 d, vec3 dir, vec3 col, float size, float glow, float crescent, float rings) {
	vec3 n = normalize(dir);
	float c = dot(d, n);
	float ang = acos(clamp(c, -1.0, 1.0));
	float body = smoothstep(size, size * 0.92, ang);
	if (crescent > 0.0) {  // a second, offset circle bites the moon
		vec3 side = normalize(cross(n, vec3(0.0, 1.0, 0.0)));
		vec3 n2 = normalize(n + side * size * crescent * 1.6);
		float ang2 = acos(clamp(dot(d, n2), -1.0, 1.0));
		body *= 1.0 - smoothstep(size * 0.98, size * 0.9, ang2) * 0.92;
	}
	vec3 out_col = col * body * 0.95;  // (under the bloom's threshold: it keeps its colour)
	out_col += col * pow(max(0.0, 1.0 - ang / (size * 9.0)), 3.0) * glow;  // the glow round it
	if (rings > 0.0) {  // a tilted ring, an ellipse round the planet
		vec3 side = normalize(cross(n, vec3(0.0, 1.0, 0.0)));
		vec3 up = normalize(cross(side, n));
		vec3 p = d / max(c, 0.001) - n;  // where d meets the plane facing us
		vec2 q = vec2(dot(p, side), dot(p, up) + dot(p, side) * 0.35);
		float e = length(vec2(q.x, q.y * 3.2)) / size;
		float ring = smoothstep(0.12, 0.0, abs(e - 1.9)) + 0.6 * smoothstep(0.08, 0.0, abs(e - 2.3));
		float behind = step(0.0, q.y) * body;  // the planet hides the ring's far half
		out_col += col * ring * rings * (1.0 - behind) * step(0.0, c);
	}
	return out_col;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	if (shimmer > 0.0) {  // heat haze: the horizon wobbles
		h += sin(d.x * 60.0 + TIME * 3.0) * sin(d.z * 47.0 - TIME * 2.3) * 0.004 * shimmer * smoothstep(0.25, 0.0, abs(h));
	}
	vec3 col;
	if (h >= 0.0) {
		col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), gradient_curve));
	} else {
		col = mix(horizon_color, bottom_color, pow(clamp(-h * 2.5, 0.0, 1.0), 0.6));
	}
	col += glow_color * glow_strength * exp(-abs(h) * 9.0);
	if (AT_CUBEMAP_PASS) {  // (the light the world gets from the sky: the gradient is plenty, and cheap)
		COLOR = col;
	} else {
		float above = smoothstep(-0.02, 0.06, h);
		if (nebula > 0.0) {
			vec2 p = sphere_uv(d) * vec2(6.0, 3.0);
			float n1 = fbm(p + vec2(TIME * 0.003, 0.0));
			float n2 = fbm(p * 1.7 - vec2(0.0, TIME * 0.002) + 5.0);
			col += nebula_a * smoothstep(0.45, 0.85, n1) * nebula * 0.9;
			col += nebula_b * smoothstep(0.5, 0.9, n2) * nebula * 0.7;
		}
		if (stars > 0.0) {
			float s = star_field(d, 1.0, TIME) + star_field(d.zxy, 0.55, TIME * 0.7) * 1.3;
			col += star_color * s * stars * smoothstep(-0.05, 0.12, h);
		}
		if (aurora > 0.0 && h > 0.0) {
			float a = 0.0;
			for (int i = 0; i < 3; i++) {
				float fi = float(i);
				float wave = sin(atan(d.x, -d.z) * (3.0 + fi) + TIME * (0.15 + fi * 0.07) + fi * 2.0) * 0.06;
				float band = smoothstep(0.1, 0.0, abs(h - (0.18 + fi * 0.08 + wave)));
				float curtain = 0.6 + 0.4 * noise2(vec2(atan(d.x, -d.z) * 30.0 + TIME * 0.4, fi * 7.0));
				a += band * curtain;
			}
			col += mix(aurora_a, aurora_b, smoothstep(0.1, 0.45, h)) * a * aurora * 0.55;
		}
		col += disc(d, disc_dir, disc_color, disc_size, disc_glow, disc_crescent, disc_rings);
		if (disc2_size > 0.0) {
			col += disc(d, disc2_dir, disc2_color, disc2_size, disc_glow * 0.6, disc2_crescent, 0.0);
		}
		if (clouds > 0.0 && h > 0.0) {
			vec2 p = d.xz / (h + 0.18) * cloud_scale;  // a cloud layer overhead, crowding toward the horizon
			p.x /= cloud_stretch;
			p += vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
			float n = fbm(p * 1.4);
			float cover = smoothstep(1.0 - clouds, 1.0 - clouds + 0.22, n);
			float lit = smoothstep(0.0, 0.25, fbm(p * 1.4 + vec2(0.06, 0.09)) - n + 0.12);  // a soft, lit edge
			vec3 c = mix(cloud_shade, cloud_color, lit);
			float fade = smoothstep(0.0, 0.12, h);
			col = mix(col, c, cover * fade * 0.92);
		}
		if (sparks > 0.0) {
			vec2 uv = sphere_uv(d) * vec2(90.0, 45.0);
			uv.y -= TIME * 0.35 * spark_rise;
			uv.x += sin(uv.y * 0.7 + TIME) * 0.3;
			vec2 cell = floor(uv);
			float hsh = hash2(cell + 11.0);
			vec2 f = fract(uv) - 0.5 - (vec2(hash2(cell + 1.3), hash2(cell + 2.9)) - 0.5) * 0.6;
			float dot_ = smoothstep(0.12, 0.0, length(f)) * step(0.82, hsh);
			col += spark_color * dot_ * sparks * (0.6 + 0.4 * sin(TIME * 5.0 + hsh * 30.0)) * smoothstep(-0.1, 0.05, h);
		}
		if (lightning > 0.0) {
			float beat = floor(TIME * 3.0);
			float hit = step(0.975, hash2(vec2(beat, 3.0)));
			col += vec3(0.75, 0.8, 1.0) * hit * lightning * (0.5 + 0.5 * sin(TIME * 60.0)) * above;
		}
		COLOR = col;
	}
}
