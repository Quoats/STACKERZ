shader_type spatial;
// The trails' haze (MapTrails): one picture of the island's trails, their colours already blended where they meet, laid
// over the ground in a few thin layers of drifting smoke. Each layer up is thinner, so it reads as something with depth.
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;

uniform sampler2D paint : source_color, filter_linear, repeat_disable;
uniform sampler2D flow : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 land = vec2(100.0);

varying vec2 at;
varying float up;

void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	at = VERTEX.xz;
	up = UV.x;
	VERTEX = (VIEW_MATRIX * w).xyz;
	// (a touch nearer the eye along its own line of sight: just where it was on screen, never lost in the ground)
	VERTEX *= 1.0 - min(0.3 / max(length(VERTEX), 0.3), 0.12);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec4 p = texture(paint, at / land);
	if (p.a < 0.01) {
		discard;
	}
	vec2 way = (texture(flow, at / land).rg - 0.502) * 2.0;
	// (smoke carried along the trail: two runs of it, each fading out as it starts over)
	float t = TIME * 0.28;
	float a = fract(t);
	float b = fract(t + 0.5);
	// (big slow billows, and finer wisps torn off them)
	vec2 spot = at * 0.11 + vec2(up * 0.37, up * 0.61);
	float keep = abs(1.0 - 2.0 * a);
	float big = mix(texture(noise, spot - way * a * 0.2).r, texture(noise, spot + 0.43 - way * b * 0.2).r, keep);
	vec2 fine = at * 0.31 + vec2(up * 0.71, up * 0.23) + (big - 0.5) * 0.25;
	float small = mix(texture(noise, fine - way * a * 0.42).r, texture(noise, fine + 0.27 - way * b * 0.42).r, keep);
	float n = big * 0.55 + small * 0.45;
	// (its edges eaten into by the smoke, its middle thinned by it: never one flat colour)
	float body = p.a * (0.4 + 1.25 * smoothstep(0.32, 0.68, n));
	float haze = smoothstep(0.06 + up * 0.16, 0.9, body) * smoothstep(0.0, 0.2, p.a);
	float glow = pow(p.a, 3.0) * (1.0 - up) * (0.75 + 0.25 * sin(TIME * 1.6 - dot(at, way) * 1.1));
	// (motes of light carried along in it)
	float mote = smoothstep(0.7, 0.8, texture(noise, at * 0.55 - way * TIME * 0.12 + up).r) * smoothstep(0.25, 0.7, p.a);
	float light = clamp(haze * 0.06 + glow * 0.24 + mote * 0.6, 0.0, 0.85);
	ALBEDO = mix(p.rgb * p.rgb * 0.14 + p.rgb * 0.86, vec3(1.0), light);  // (a little deeper than the pin: it shows on sand and snow)
	ALPHA = clamp(haze * mix(0.6, 0.36, up) + glow * 0.16 + mote * 0.3, 0.0, 0.82);
}
