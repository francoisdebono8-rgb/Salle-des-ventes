shader_type spatial;
// Parquet à bâtons rompus, ciré.
uniform vec3 wood_a : source_color = vec3(0.30, 0.16, 0.08);
uniform vec3 wood_b : source_color = vec3(0.22, 0.11, 0.05);
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz * vec2(1.4, 1.4);
	vec2 q = vec2(p.x + p.y, p.y - p.x);
	vec2 cell = floor(q * vec2(1.0, 4.0));
	float alt = mod(cell.x + floor(cell.y / 1.0), 2.0);
	vec2 f = fract(q * vec2(1.0, 4.0));
	float seam = smoothstep(0.0, 0.03, f.x) * smoothstep(0.0, 0.06, f.y);
	float n = h(cell);
	float grain = 0.85 + 0.15 * sin((alt > 0.5 ? q.x : q.y) * 90.0 + n * 20.0);
	vec3 col = mix(wood_a, wood_b, n * 0.7 + alt * 0.2) * grain * mix(0.45, 1.0, seam);
	ALBEDO = col;
	ROUGHNESS = 0.35;
	SPECULAR = 0.6;
}
