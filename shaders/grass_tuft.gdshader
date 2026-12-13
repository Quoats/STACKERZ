shader_type spatial;
render_mode cull_disabled, specular_disabled;

// The open islands' grass tufts and wildflowers (MapBuilder.grass): a few low blades each, swaying in the wind.
// COLOR.a of a vertex says how far up the blade it is (0 at the root: it never moves). Each tuft's own tint comes
// in as its instance colour. Presentation only: nothing simulated touches them.

uniform float sway = 0.12;
varying vec3 tint;

void vertex() {
	tint = INSTANCE_CUSTOM.rgb;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.7 + w.x * 0.21 + w.z * 0.17;
	float gust = sin(t) * 0.6 + sin(t * 2.3 + w.x * 0.5) * 0.4;
	VERTEX.x += gust * sway * COLOR.a;
	VERTEX.z += cos(t * 0.8) * sway * 0.5 * COLOR.a;
}

void fragment() {
	ALBEDO = mix(COLOR.rgb, COLOR.rgb * tint * UV.y, UV.x);  // (UV.y: a blade's brightening, kept out of its 0..1 vertex colour)
	ROUGHNESS = 1.0;
}
