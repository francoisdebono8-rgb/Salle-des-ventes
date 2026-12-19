shader_type spatial;
// Velours rouge à motif damassé, pour les murs de la salle. Le motif suit les coordonnées
// du monde, donc il reste à la même taille quelle que soit la taille du mur.
uniform vec3 base : source_color = vec3(0.30, 0.065, 0.07);
uniform vec3 motif : source_color = vec3(0.35, 0.085, 0.085);
uniform float tile = 0.55;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = (abs(NORMAL.x) > 0.5 ? wp.zy : wp.xy) / tile;
	vec2 c = fract(p) - 0.5;
	vec2 cell = floor(p);
	if (mod(cell.x + cell.y, 2.0) > 0.5) c = c.yx;
	float r = length(c * vec2(1.0, 0.75));
	float petal = 0.5 + 0.5 * cos(atan(c.y, c.x) * 4.0);
	float m = smoothstep(0.30, 0.27, r - petal * 0.12) * smoothstep(0.08, 0.11, r);
	float pile = 0.9 + 0.1 * sin(wp.y * 40.0 + wp.x * 3.0);
	ALBEDO = mix(base, motif, m) * pile;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
