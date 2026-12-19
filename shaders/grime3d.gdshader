shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Une toile encrassée posée sur l'étal : on ne voit que la crasse et, dessous, l'ombre des couleurs.
uniform sampler2D painting : source_color, filter_linear;
uniform float level = 2.0;
uniform float seed = 1.0;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.0) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), u.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int k = 0; k < 5; k++) { v += a * n(p); p *= 2.03; a *= 0.5; } return v; }

void fragment() {
	// Couleurs de la toile très floues (moyenne de quelques points).
	vec3 c = vec3(0.0);
	for (int i = 0; i < 9; i++) {
		vec2 o = vec2(float(i % 3), float(i / 3)) / 3.0 + 0.16;
		c += texture(painting, mix(UV, o, 0.55)).rgb;
	}
	c /= 9.0;
	vec2 p = UV * vec2(6.0, 5.0);
	float f = fbm(p + seed);
	vec3 base = mix(vec3(0.62, 0.48, 0.29), vec3(0.4, 0.29, 0.16), (level - 1.0) / 2.0);
	vec3 grime = base * (0.75 + f * 0.5) - smoothstep(0.62, 0.8, fbm(p * 2.7 - seed)) * 0.15;
	ALBEDO = mix(grime, grime * (0.55 + c * 0.9), 0.3 / level);
	ROUGHNESS = 0.7;
}
