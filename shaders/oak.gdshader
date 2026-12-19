shader_type spatial;
render_mode diffuse_toon, specular_toon;
// Chêne ciré : veines étirées le long des planches, nœuds, usure plus claire au centre.
uniform vec3 light_wood : source_color = vec3(0.47, 0.34, 0.23);
uniform vec3 dark_wood : source_color = vec3(0.33, 0.22, 0.14);
uniform float seed = 1.0;
varying vec3 wp;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), u.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int k = 0; k < 5; k++) { v += a * n(p); p *= 2.07; a *= 0.5; } return v; }

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = vec2(wp.x * 0.7, wp.z * 9.0);
	float warp = fbm(p * vec2(0.6, 0.25)) * 3.0;
	float rings = sin((p.y + warp) * 3.2) * 0.5 + 0.5;
	float grain = fbm(vec2(wp.x * 2.5, wp.z * 60.0));
	float knot = smoothstep(0.78, 0.92, fbm(vec2(wp.x * 1.3, wp.z * 3.0) + 11.0));
	float v = 0.5 + (rings - 0.5) * 0.35 + (grain - 0.5) * 0.5 - knot * 0.4;
	vec3 c = mix(dark_wood, light_wood, clamp(v, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = 0.55;
}
