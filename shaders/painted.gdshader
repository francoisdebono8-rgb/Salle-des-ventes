shader_type canvas_item;
// Rendu « peint » de la maquette 3D : contours à l'encre (là où la couleur change),
// ombres en aplats, grain de papier et ton d'imprimé chaud. Posé sur le SubViewportContainer.
uniform float edge_strength : hint_range(0.0, 1.0) = 0.85;
uniform float edge_threshold : hint_range(0.0, 1.0) = 0.17;
uniform float levels : hint_range(2.0, 16.0) = 7.0;
uniform float flatten : hint_range(0.0, 1.0) = 0.4;
uniform float paper : hint_range(0.0, 0.3) = 0.10;
uniform vec3 ink = vec3(0.16, 0.09, 0.06);

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), u.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), u.x), u.y);
}
float L(sampler2D tx, vec2 uv) { return lum(texture(tx, uv).rgb); }

void fragment() {
	// Un léger tremblé de la main sur le trait.
	vec2 wob = (vec2(n(UV * 90.0), n(UV * 90.0 + 7.0)) - 0.5) * TEXTURE_PIXEL_SIZE * 2.0;
	vec2 px = TEXTURE_PIXEL_SIZE * 1.4;
	vec2 uv = UV + wob;
	float tl = L(TEXTURE, uv + px * vec2(-1, -1)), t = L(TEXTURE, uv + px * vec2(0, -1)), tr = L(TEXTURE, uv + px * vec2(1, -1));
	float l = L(TEXTURE, uv + px * vec2(-1, 0)), r = L(TEXTURE, uv + px * vec2(1, 0));
	float bl = L(TEXTURE, uv + px * vec2(-1, 1)), b = L(TEXTURE, uv + px * vec2(0, 1)), br = L(TEXTURE, uv + px * vec2(1, 1));
	float gx = (tr + 2.0 * r + br) - (tl + 2.0 * l + bl);
	float gy = (bl + 2.0 * b + br) - (tl + 2.0 * t + tr);
	float e = length(vec2(gx, gy));
	vec3 c = texture(TEXTURE, UV).rgb;
	// Aplats : la luminosité est ramenée à quelques paliers, la teinte reste.
	float lu = max(lum(c), 0.001);
	float q = floor(lu * levels + 0.5) / levels;
	c *= mix(1.0, q / lu, flatten);
	// Papier : une marbrure lente et un grain fin.
	float pp = n(UV * vec2(140.0, 80.0)) * 0.6 + n(UV * vec2(700.0, 400.0)) * 0.4;
	c *= 1.0 - paper * 0.5 + pp * paper;
	// L'encre, plus franche dans les ombres.
	float ed = smoothstep(edge_threshold, edge_threshold + 0.18, e) * edge_strength;
	c = mix(c, ink, ed * (0.75 + 0.25 * (1.0 - lu)));
	// Ton d'imprimé chaud.
	c = mix(c, c * vec3(1.05, 1.0, 0.9), 0.6);
	COLOR = vec4(c, 1.0);
}
