shader_type canvas_item;
// La crasse d'une toile de grenier : vernis jauni, suie, toiles d'araignée de craquelures.
// mask (R) : 1 = encore sale, 0 = nettoyé. dmg (R) : peinture abîmée par le solvant.
uniform sampler2D mask : filter_linear;
uniform sampler2D dmg : filter_linear;
uniform float level : hint_range(1.0, 3.0) = 2.0;
uniform float seed = 1.0;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;   // fondu final quand la toile est propre

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.0) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), u.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int k = 0; k < 5; k++) { v += a * n(p); p *= 2.03; a *= 0.5; } return v; }

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	float m = texture(mask, UV).r * (1.0 - reveal);
	vec2 p = UV * vec2(9.0, 7.0);
	float f = fbm(p + seed);
	float spots = smoothstep(0.62, 0.8, fbm(p * 2.7 - seed));
	float cracks = smoothstep(0.03, 0.0, abs(fbm(p * 1.3 + 3.0) - 0.5)) * 0.6;
	vec3 base = mix(vec3(0.66, 0.51, 0.31), vec3(0.45, 0.33, 0.18), (level - 1.0) / 2.0);
	vec3 grime = base * (0.75 + f * 0.5) - spots * 0.18 - cracks * 0.25;
	// Sous une crasse légère, on devine les couleurs de la toile (le « et si c'était… »).
	vec3 ghost = mix(grime, grime * (0.6 + paint.rgb * 0.8), 0.32 / level);
	// Bord de la zone frottée : un liseré humide plus sombre.
	float edge = smoothstep(0.15, 0.45, m) * smoothstep(0.85, 0.5, m);
	vec3 col = mix(paint.rgb, ghost, smoothstep(0.08, 0.55, m));
	col *= 1.0 - edge * 0.25;
	float d = texture(dmg, UV).r;
	col = mix(col, vec3(0.93, 0.89, 0.8), d * 0.85);
	COLOR = vec4(col, paint.a);
}
